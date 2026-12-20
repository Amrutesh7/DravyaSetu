# Knowledge service

The FastAPI service provides retrieval-augmented plant answers, translation, speech transcription, speech synthesis and conversation summarization. Spring Boot is the application gateway.

## Setup

Use Python 3.11 and install `requirements.txt` in a virtual environment. Configure `GEMINI_API_KEY` for answer generation and translation, and `GROQ_API_KEY` for speech transcription. `LLM_MODELS` can override the Gemini fallback chain. Edge TTS requires network access.

Set `QDRANT_URL` and optionally `QDRANT_API_KEY` for a remote Qdrant instance. Without a URL, the service uses `knowledge-base/qdrant_data`. The collection is `dravyasetu_plants`.

```sh
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8002
```

The checked-in chunks can be indexed with `python scripts/index_chunks.py`. This command **deletes and recreates** the configured collection. Use a dedicated development target. The source preparation scripts are under `scripts/`.

## Routes

- `GET /health` reports service health.
- `POST /knowledge/chat` and `POST /api/v1/chat` accept text chat requests.
- `POST /api/v1/chat/audio` accepts multipart audio.
- `POST /api/v1/chat/memory/summarize` summarizes conversation messages.

See [the API contract](../docs/api/knowledge-api.md) for request and response fields. The language configuration supports English, Hindi, Kannada, Tamil and Telugu.
