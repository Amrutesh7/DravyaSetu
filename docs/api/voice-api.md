# Voice chat and playable answer audio

Verified against the deployed Knowledge OpenAPI and a synthetic live voice request
on 2026-11-30. This supersedes the voice-pending sections of the 2026-11-28 frontend
PDF. The implementation must be deployed before the hosted Spring Boot route changes.

## Public frontend endpoint

`POST https://dravyasetu-backend.onrender.com/api/v1/chat/voice`

Authentication: `Authorization: Bearer <access-token>`.
Request body: `multipart/form-data`; browser clients must let FormData set its boundary.

| Field | Required | Meaning |
|---|---|---|
| `audio` | yes | One nonempty binary audio file; default maximum 10 MiB |
| `session_id` | no | Existing caller-owned UUID. Omit or leave empty for a new conversation; use the returned UUID for later voice or text turns. |
| `plant_id` | no | Shared `PLANT_###` code; a continuing session inherits its plant when omitted |
| `input_language` | no | `en`, `hi`, `kn`, `ta`, `te`; omit or send `auto` for provider language detection |
| `response_language` | no | Answer language: `en`, `hi`, `kn`, `ta`, `te`; defaults to `en` |
| `language` | no | Legacy alias used for input/response language when their explicit fields are omitted |
| `generate_audio` | no | Boolean form text; defaults to `true`. Send `false` for transcription + a text answer without spoken output. |

Supported declared MIME types are MP3 (`audio/mpeg`), WAV (`audio/wav`), OGG,
WebM, MP4/M4A, AAC and FLAC. Common aliases and codec parameters such as
`audio/webm;codecs=opus` are accepted. Native clients using
`application/octet-stream` must provide a supported filename extension.
The complete multipart request remains subject to the application's 50 MiB limit.

```bash
curl -X POST \
  'https://dravyasetu-backend.onrender.com/api/v1/chat/voice' \
  -H 'Authorization: Bearer <access-token>' \
  -F 'audio=@question.webm;type=audio/webm' \
  -F 'plant_id=PLANT_033' \
  -F 'response_language=en' \
  -F 'generate_audio=true'
```

Spring Boot validates the upload and session ownership, generates the request and
first-session IDs, and forwards the original file bytes and filename to the
Knowledge service. It does not transcode the recording, run STT, or convert audio
bytes into a Java text string. Recognition belongs to the Knowledge service.
Frontend `conversation_context` is not trusted; stored rolling summaries and recent
messages are used automatically for both voice and text turns.
Voice requests are not idempotent. Disable duplicate submissions and, after an
uncertain timeout, check session history before retrying the same recording.

Telugu uses `te`: send `input_language=te` and `response_language=te` for Telugu
voice chat, or omit the input language for automatic detection. Text chat uses
JSON `language: "te"`. Populate the frontend language selector from
`GET /api/v1/languages`; the list now includes `{"code":"te","name":"Telugu"}`.

## Frontend response

HTTP `200`, `Content-Type: application/json`. Illustrative values:

```json
{
  "request_id": "voice-example-1",
  "session_id": "674c87b0-3a24-417f-9f9e-dc5251c3c133",
  "detected_language": "en",
  "transcript": "Tell me about Tulasi.",
  "answer": "Example grounded answer supplied by the knowledge service.",
  "language": "en",
  "sources": [
    {"source_id": "SRC_001", "title": "Tulasi reference", "reference": "Example publication"}
  ],
  "voice_output": {
    "available": true,
    "audio_url": "https://example.invalid/answer.mp3?signature=EXAMPLE",
    "content_type": "audio/mpeg",
    "format": "mp3",
    "language": "en"
  },
  "warnings": []
}
```

Only the provider's audio field is base64. `transcript`, `answer`, `sources` and
the surrounding JSON are ordinary data. Spring Boot decodes `audio_base64` into
audio bytes, validates the output format/container and size, uploads the decoded
file to private B2, and replaces the binary field with a signed `audio_url`.
Frontend clients do not have to decode base64. B2 access keys never go to clients.

For React, display the transcript/answer and use the returned URL directly:

```jsx
{response.voice_output?.available && (
  <audio controls src={response.voice_output.audio_url} />
)}
```

The main API call requires a bearer token; the temporary B2 URL is already signed
and does not require a separate Authorization header. Native Flutter can pass this
HTTPS URL to its audio player. Fetch/Web Audio processing may require the bucket's
CORS configuration; ordinary media playback and JSON API CORS are separate concerns.

`generate_audio=false` returns `voice_output: null`, even if a provider unexpectedly
supplies audio. If requested TTS is unavailable, the provider can return null or
`{"available":false,"message":"..."}` with a usable text answer and warnings.
The frontend must handle these cases. Do not invent a playable URL from missing data.

## History and persistence

The recognized transcript becomes the stored USER message. The text answer and
sources become the ASSISTANT message, in the same atomic turn transaction.
Original uploaded recordings are forwarded but not archived by this feature.

V28 adds nullable answer-audio metadata to `chat_messages`: `audio_storage_key`,
`audio_content_type`, `audio_format`, `audio_language` and `audio_size_bytes`.
Bytes remain in B2. Neither base64 nor expiring URLs are stored in PostgreSQL.
The database requires complete, valid metadata on assistant messages only and
unique nonnull audio keys. Existing messages, sessions and V27 summaries are preserved.

`GET /api/v1/chat/sessions/{sessionId}/messages` now includes an additive
`voice_output` field per message. It is null for messages without an archived
answer file; otherwise it contains a freshly signed playback URL. Refresh this
history route to renew an expired URL (default lifetime: 60 minutes). A temporary
signing/storage problem returns `available:false` for that history item without
discarding its text. Cross-user sessions still return 404 before provider/storage access.

Failed turn persistence removes unreferenced uploaded output when rollback is
confirmed. If commit status cannot be checked, cleanup is deferred rather than
deleting an audio object that might already be referenced by a committed message.

## Internal Knowledge contract

Base: `https://dravyasetu-knowledge-service.onrender.com`.
Route: `POST /api/v1/chat/audio`, multipart form data.

- `audio`: original binary file, original MIME/codec parameters and filename.
- `request_id`, `session_id`: required backend-controlled strings.
- `input_language`: omitted for automatic recognition.
- `response_language`: requested answer language.
- `plant_id`: optional shared plant code.
- `conversation_context`: a JSON-encoded string containing `summary` and
  chronological `recent_messages`, not a multipart nested object.
- `generate_audio`: `true` or `false` form text.

The successful JSON response has the existing nine chat fields. The observed
provider voice payload is:

```json
{
  "audio_base64": "<base64-encoded-audio-bytes>",
  "format": "mp3",
  "language": "en"
}
```

The live provider returned a recognized transcript, answer, sources and a valid
77.016-second MP3 (462096 decoded bytes) for a synthetic spoken request. This
verifies the provider path and observed encoding; it is not a general recognition
accuracy benchmark. Client fixture tests verify exact byte forwarding, JSON context
encoding and controlled provider failures. The actual Java decoding/storage path
also uploaded the synthetic MP3 to private B2, fetched byte-identical audio through
a signed URL (200), checked anonymous denial (401), and confirmed deletion of the
temporary object. No Neon/user data was used. Hosted frontend acceptance remains
tracked in `docs/DEPLOYMENT_CHECKLIST.md`.

## Configuration and errors

| Setting | Default / requirement |
|---|---|
| `SPRING_PROFILES_ACTIVE` | Include `real-knowledge` to call the real provider |
| `KNOWLEDGE_AUDIO_PATH` | `/api/v1/chat/audio` |
| `CHAT_VOICE_MAX_INPUT_BYTES` | `10485760` (at most the global 10 MiB file limit) |
| `CHAT_VOICE_MAX_OUTPUT_BYTES` | `10485760` decoded bytes (configurable up to 20 MiB) |
| `KNOWLEDGE_CONNECT_TIMEOUT_MS` | `10000` |
| `KNOWLEDGE_READ_TIMEOUT_MS` | `90000` per provider call |
| `B2_STORAGE_ENABLED` | `true` with the existing complete B2 settings for playable audio |
| `B2_PRESIGN_TTL` | `60m` |

No new provider key or additional transcription model is required in Spring Boot.
Text `POST /api/v1/chat` also uses the same decoded-audio path when its JSON body
sets `generate_audio:true`; its default remains false.

- `400 INVALID_REQUEST`: missing/empty/unsupported audio, invalid language/UUID/boolean.
- `401 AUTH_REQUIRED`: missing, expired or revoked token.
- `404 NOT_FOUND`: missing or non-owned session.
- `413 UPLOAD_TOO_LARGE`: input exceeds the audio or multipart limits.
- `429 RATE_LIMITED`: voice uploads remain limited to 10/minute per IP by default.
- `503 KNOWLEDGE_SERVICE_UNAVAILABLE`: provider/network failure, invalid transcript,
  request/session mismatch, corrupt/overlarge base64 or invalid output audio metadata.
- `503 STORAGE_UNAVAILABLE`: decoded audio cannot be archived/signed, including when
  B2 is disabled but the provider returns an audio file. Use `generate_audio=false`
  for a text-only response while storage is unavailable.

Provider 422 validation details and internal stack traces are not passed through as
public schemas/errors. Preserve `X-Request-Id` / `error.request_id` for diagnostics.
This route no longer deliberately returns the old `501 VOICE_INPUT_UNSUPPORTED` stub.
