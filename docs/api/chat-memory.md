# Rolling chat memory

Spring Boot owns conversation persistence. Person 3's Knowledge service generates
summaries and consumes memory supplied by Spring Boot. Frontend clients keep using
`POST /api/v1/chat` with the returned `session_id`; no new public endpoint, summary
field or client-controlled history is required. Voice turns now use the same memory
flow: recognized transcripts are saved as user messages. See [voice API](voice-api.md).

## Verified internal routes

Base: `https://dravyasetu-knowledge-service.onrender.com`.
The public provider OpenAPI was inspected on 2026-11-28.

- Text chat: `POST /knowledge/chat` (provider alias: `/api/v1/chat`).
- Summarization: `POST /api/v1/chat/memory/summarize`.
- Schemas: `shared/contracts/knowledge-request.schema.json`,
  `knowledge-summary-request.schema.json`, `knowledge-summary-response.schema.json`.

An internal text request now keeps the current question separate from memory:

```json
{
  "request_id": "chat-request-8",
  "session_id": "c6e9fd7d-137b-4e1a-9d12-75c3a45544c1",
  "message": "Can you explain that more simply?",
  "input_type": "text",
  "input_language": "en",
  "response_language": "en",
  "plant_id": "PLANT_033",
  "conversation_context": {
    "summary": "The user asked about Tulasi and prefers brief explanations.",
    "recent_messages": [
      {"role": "user", "content": "What does that term mean?"},
      {"role": "assistant", "content": "Here is the meaning..."}
    ]
  },
  "generate_audio": false
}
```

New sessions send `summary: null` and `recent_messages: []`. The existing public
legacy `conversation_context` array remains ignored: memory always comes from the
authenticated session in PostgreSQL, never from a caller-supplied summary.

## Trigger and persistence

Before a follow-up calls the text service, Spring Boot checks committed messages
after the session's last summary cursor. With defaults, it summarizes when there
are at least **14 unsummarized individual messages** (normally seven user/assistant
pairs), or roughly **2,000 estimated tokens**, while retaining six recent messages.
The first summary therefore normally happens on the eighth user request, after
seven successful turns have committed. The current question is not included in
the summary and is persisted only with its successful answer.

The oldest eligible prefix is sent with any existing summary. Prefixes end at an
assistant message to avoid splitting a normal turn. The provider is expected to
merge the new prefix into the previous summary.

```json
{
  "request_id": "chat-request-8",
  "session_id": "c6e9fd7d-137b-4e1a-9d12-75c3a45544c1",
  "existing_summary": null,
  "messages_to_summarize": [
    {"message_id": "101", "role": "user", "content": "Tell me about Tulasi.", "created_at": "2026-11-28T09:00:00Z"},
    {"message_id": "102", "role": "assistant", "content": "Here is an overview...", "created_at": "2026-11-28T09:00:05Z"}
  ],
  "summary_max_tokens": 500,
  "language": "en",
  "metadata": {}
}
```

Expected provider response:

```json
{
  "request_id": "chat-request-8",
  "session_id": "c6e9fd7d-137b-4e1a-9d12-75c3a45544c1",
  "summary": "The user asked for an overview of Tulasi.",
  "summarized_message_count": 2,
  "summarized_through_message_id": "102",
  "summary_token_count": 12,
  "warnings": []
}
```

Only matching request/session IDs, a nonblank bounded summary, the exact batch
count and exact last message ID are accepted. Summary state is saved in
`chat_sessions` by V27:

- `conversation_summary`: rolling text.
- `summary_through_message_id`: last covered database message ID; zero initially.
- `summary_message_count`: cumulative count of covered messages.
- `summary_token_count`: provider-reported size of the current summary.
- `summary_updated_at`: time the summary was stored.

All original messages and sources remain in `chat_messages`; none are deleted.
The same summary is reused on later turns and after application restarts.

## Concurrency, limits and failure behavior

No database lock or transaction is held while waiting for remote summarization.
A short transaction locks the caller-owned session and updates it only if its
summary cursor still matches the original snapshot. A concurrent loser reloads
the winner's memory. The persistence service verifies that every covered message
belongs to the same session and the cursor ends on an assistant message.

At most one remote summary batch is attempted per follow-up. Each batch defaults
to at most 64 messages. Existing very long sessions catch up across later turns;
while catching up, the prompt uses the stored summary and latest raw-message
window. It does not claim that the summary already covers the intervening backlog.

Summary failure, malformed metadata or a failed summary transaction leaves the
previous cursor/summary intact and text chat continues with saved memory and recent
context. The next eligible turn retries compression. A summary can commit before
the subsequent text call fails: it still describes only older committed messages.
Chat-call failures keep their existing public `503 KNOWLEDGE_SERVICE_UNAVAILABLE`.

Recent context is chronological, capped by both message count and Unicode-character
budget. If the newest message alone exceeds the budget, a prefix is supplied;
database history is unchanged. Estimated input tokens are `ceil(code points / 4)`:
this is a trigger heuristic, not the model's exact tokenizer or context-window
guarantee, particularly for non-English text. Output `summary_max_tokens` uses the
provider's accepted 100-2000 range.

Summarization is synchronous before the chat call. With 90-second upstream reads,
one follow-up can involve two remote calls; frontend/proxy timeouts must allow for
that. Logs contain operation/request/session IDs and counts, not conversation text.

## Configuration

| Environment variable | Default | Meaning |
|---|---|---|
| `KNOWLEDGE_SUMMARIZE_PATH` | `/api/v1/chat/memory/summarize` | Internal provider route |
| `CHAT_HISTORY_ENABLED` | `true` | Enable all backend memory; false sends empty context |
| `CHAT_HISTORY_MESSAGE_LIMIT` | `6` | Recent raw messages; an even integer from 2 to 100 |
| `CHAT_HISTORY_CHAR_LIMIT` | `2000` | Maximum total raw recent-message Unicode characters |
| `CHAT_SUMMARY_ENABLED` | `true` | Generate/refresh summaries; false still uses existing saved summaries |
| `CHAT_SUMMARY_TRIGGER_MESSAGES` | `14` | Unsummarized message trigger, strictly above retained count |
| `CHAT_SUMMARY_TRIGGER_ESTIMATED_TOKENS` | `2000` | Approximate unsummarized input-token trigger |
| `CHAT_SUMMARY_MAX_TOKENS` | `500` | Requested output summary budget; 100-2000 |
| `CHAT_SUMMARY_BATCH_MESSAGE_LIMIT` | `64` | Max older messages per summary call; 2-200 |

Provider URL and connect/read timeouts are shared with the existing Knowledge
client. Compose files forward these options; Render can use the application
defaults or explicit environment overrides. No new secret is required.

Apply the additive V27 migration by deploying the updated application with Flyway
enabled. Do not edit or re-run earlier migrations, clear chat history or reset Neon.
Local database tests use isolated PostgreSQL containers. Synthetic live summary
requests returned 503 during the 2026-11-28 integration. The diagnostic response explicitly
reported `LLM_UNAVAILABLE` with "The summarization service is temporarily
unavailable." Person 3 must resolve that provider-side issue; successful local
fixtures do not establish that the deployed summarizer is operational.
