# DravyaSetu Knowledge Service API

## Ownership
- Provider: Person 3 — RAG + Knowledge + Language + Voice
- Consumer: Person 2 — Spring Boot backend
- Web and Mobile clients do not call the Knowledge Service directly.

## Deployed service
- Base URL: `https://dravyasetu-knowledge-service.onrender.com`
- OpenAPI document: `/openapi.json`, interactive docs: `/docs`
- Exposed routes: `GET /health`, `GET /`, `POST /knowledge/chat` (alias `/api/v1/chat`),
  `POST /api/v1/chat/audio`, and `POST /api/v1/chat/memory/summarize`.
- Audio uploads use `/api/v1/chat/audio`; there is no `/knowledge/chat/voice` alias.

The Render instance sleeps when idle, so the first request after a quiet period can take tens
of seconds. The backend therefore uses a `90s` read timeout by default and a `10s` connect
timeout, both configurable (`KNOWLEDGE_READ_TIMEOUT_MS`, `KNOWLEDGE_CONNECT_TIMEOUT_MS`).

## Chat request contract
`POST /knowledge/chat`, `Content-Type: application/json`.

The backend also sends `X-Request-Id` so a slow call can be traced even if the response is lost.

```json
{
  "request_id": "REQ_001",
  "session_id": "SESSION_001",
  "message": "What are the traditional uses of Tulasi?",
  "input_type": "text",
  "input_language": "en",
  "response_language": "en",
  "plant_id": "PLANT_033",
  "conversation_context": {
    "summary": null,
    "recent_messages": []
  },
  "generate_audio": false
}
```

| Field | Required | Notes |
| --- | --- | --- |
| `request_id` | yes | Trace identifier created by Spring Boot. |
| `session_id` | yes | Backend-generated UUID identifying the chat session; history is currently owned by Spring Boot. |
| `message` | yes | Current question only; the public backend caps it at 4000 characters. |
| `input_type` | no | Fixed literal `"text"`; the route rejects audio. |
| `input_language` | no | Defaults to `en`. The backend sends the caller's requested language. |
| `response_language` | no | Defaults to `en`. |
| `plant_id` | no | Shared `PLANT_###` identity from `shared/constants/plant-classes.json`. |
| `generate_audio` | no | `true` asks for `voice_output` metadata. Defaults to `false`. |
| `conversation_context` | no | Object with `summary` (string/null) and chronological `recent_messages` (role/content objects); supplied by the backend. |

Spring Boot accepts `en`, `hi`, `kn`, `ta` and `te` (Telugu). The public text
request's `language` becomes both internal language fields; voice requests can
select input and response languages independently. The deployed Knowledge text
endpoint returned HTTP 200 with a Telugu answer for `te` on 2026-12-11.

## Chat response contract
`HTTP 200`, `Content-Type: application/json`.

```json
{
  "request_id": "REQ_001",
  "session_id": "SESSION_001",
  "detected_language": "en",
  "transcript": null,
  "answer": "Tulasi is traditionally used for various purposes...",
  "language": "en",
  "sources": [
    {
      "source_id": "SRC_001",
      "title": "Tulasi",
      "reference": "Tulasi.pdf"
    }
  ],
  "voice_output": null,
  "warnings": []
}
```

The response MUST conform to `shared/contracts/knowledge-response.schema.json`. All nine
fields are required; `transcript` is `null` for text input and `voice_output` is `null`
unless `generate_audio` was requested.

## Conversation memory
Person 3's service consumes structured memory but persistence belongs to Person 2.
Spring Boot sends `conversation_context.summary` and `recent_messages` separately
from the current question. It automatically calls the new summary endpoint when
unsummarized history reaches a configurable message/estimated-token threshold.
Summaries, their coverage cursor and all original messages remain in PostgreSQL.
The existing text response shape and public frontend request are unchanged.

See [rolling chat memory](chat-memory.md) for the verified summary request/response,
V27 storage fields, thresholds, bounded catch-up and concurrency/failure handling.

## Voice capability
- Voice input is accepted by `POST /api/v1/chat/audio` as multipart `audio`,
  required `request_id` / `session_id`, optional `input_language`, `response_language`,
  `plant_id`, JSON-string `conversation_context` and `generate_audio` (default true).
- Spring Boot forwards the recording without transcoding, persists the returned
  transcript as the user message, and shares rolling memory with text chat.
- Verified live output contains `audio_base64`, `format` and `language` inside
  `voice_output`. Spring Boot decodes the audio, archives it privately in B2 and
  returns a signed playback URL. Text chat can request the same TTS flow.
- See [voice API](voice-api.md) for frontend examples, limits, V28 persistence and
  null/unavailable-output handling. The normalized public audio metadata differs
  from the provider's base64 payload.

## Error handling
Knowledge-service failures must be controlled responses, not Python stack traces. The backend
maps any transport failure, timeout, or non-2xx response to
`503 KNOWLEDGE_SERVICE_UNAVAILABLE`. Runtime logs include the request ID, duration,
upstream HTTP status or a DNS/TLS/connect/read failure category. Request/response
bodies are not included in these diagnostic messages. Response validation failures
also log their request ID and reason. A public 503 alone does not distinguish
transport failure from an invalid upstream response; inspect the correlated log.

Documented knowledge-domain error codes include:
- `KNOWLEDGE_NOT_FOUND`
- `RETRIEVAL_FAILED`
- `LLM_UNAVAILABLE`
- `LANGUAGE_UNSUPPORTED`
- `STT_FAILED`
- `TTS_FAILED`
- `INVALID_REQUEST`

## Plant context
When a user asks a plant-specific question, Person 2 passes the shared `plant_id` to the
Knowledge Service. Person 3 uses it to prioritize the correct plant knowledge. Plant identity
must never be renumbered by Person 3.

## Boundary rule
Do not expose a second public frontend API from the Knowledge Service.
