# DravyaSetu

**AI-powered medicinal plant identification and knowledge assistance**

DravyaSetu is a student prototype for exploring medicinal plants through image identification, a searchable catalogue and a multilingual knowledge assistant. A React web application and a Flutter Android application use a Spring Boot API. Separate Python services provide visual inference and retrieval-augmented answers.

The system is intended for education and research. Image predictions, confidence scores and generated answers cannot establish that a plant is safe to consume or treat a medical condition. Consult qualified experts for identification and medical decisions.

## Architecture

```text
React web ─────┐
               ├── Spring Boot API ── PostgreSQL / Flyway
Flutter Android┘          │
                          ├── AI service · FastAPI / PyTorch
                          ├── Knowledge service · FastAPI / Qdrant / Gemini
                          └── Private media · Backblaze B2 (optional)
```

The clients communicate with the public backend. Spring Boot owns authentication, application persistence and service orchestration. The AI service owns image inference and visual explanations. The Knowledge service owns retrieval, generation, translation and voice processing. Shared plant IDs connect all components.

| Component | Location | Responsibility |
| --- | --- | --- |
| Web | [web/](web/README.md) | Responsive workspace, account flows, identification, library and assistant |
| Android | [mobile/](mobile/README.md) | Flutter client, camera/gallery, history and voice interaction |
| Backend | [backend/](backend/README.md) | Public API, security, database, orchestration and persistence |
| Computer vision | [ai-service/](ai-service/README.md) | Image quality screening, classification and explanations |
| Knowledge | [knowledge-service/](knowledge-service/README.md) | Retrieval, grounded generation, multilingual processing and voice |
| Contracts | [shared/](shared/) | Plant identities, languages, errors, schemas and examples |
| Documentation | [docs/](docs/) | Architecture, API contracts, database and deployment guidance |

## What we built

### Computer vision

The AI service uses a PyTorch EfficientNetV2-S classifier with 34 plant classes. It checks image quality, preprocesses images, evaluates confidence and can return a known or unknown result. Multiple images are combined using evidence fusion. The response can include alternatives, similar species and Grad-CAM heatmaps encoded as JPEG data.

Dataset tooling covers source inventory, image review, exact and perceptual duplicate checks, preprocessing and evaluation. The initial dataset documentation reports 6,017 images split into 4,793 training, 612 validation and 612 test images. The checked-in evaluation summary reports 602 correct predictions out of 612 test images, or 98.37% accuracy. These measurements describe that test set and do not establish accuracy on arbitrary field photographs.

The default model uses `ai-service/artifacts/models/efficientnet_v2_s.pth` and its class mapping. The service also supports a configured candidate model variant when its artifacts are available. See [model metadata](ai-service/artifacts/models/model_metadata.json), [AI API](docs/api/ai-api.md) and [evaluation artifacts](ai-service/artifacts/evaluation/).

### Backend and database

The Java 21 Spring Boot backend exposes `/api/v1`. It implements registration and email verification, login and logout, password recovery, role-based authorization, request validation, rate limiting and structured errors. PostgreSQL stores accounts, plant records, identification history, chat sessions and messages. Flyway migrations preserve the database history through V28.

Identification accepts repeated image parts, calls the AI service, validates the result and saves application records. Idempotency keys protect repeated submissions. When B2 is configured, the backend archives images and heatmaps privately and issues expiring playback or display URLs. Without storage, persistent media and playable generated audio are unavailable.

Text and voice chat use the Knowledge service. The backend stores conversation history and maintains rolling summaries for longer sessions. It sends recent messages and summary context to the service. Optional answer audio is decoded and stored in B2. Local mail can be captured by Mailpit and production mail can use Brevo.

### Knowledge and languages

The knowledge pipeline extracts and cleans source documents, maps sections to plant IDs, chunks text and indexes embeddings in Qdrant. FastEmbed supplies a 384-dimensional MiniLM embedding. Retrieval can search a selected plant, general knowledge or the plant collection. Gemini generates responses from retrieved passages and returns source metadata.

English, Hindi, Kannada, Tamil and Telugu are supported by the backend and knowledge language configuration. The service translates questions and answers when needed. Groq Whisper transcribes voice input and Edge TTS generates speech output. Provider access and network availability are required for those operations. Source references may be marked pending verification when the registry lacks a verified reference.

### Web and mobile

Both clients provide account access, plant search and details, image submission, result and evidence views, identification history, and a text/voice assistant with conversation history. The web client uses React, TypeScript, Vite and React Router. Flutter uses Riverpod, go_router, Dio and secure token storage. Android supports camera and gallery capture. Both clients include a compact assistant entry point.

The clients display data supplied by the API. Catalogue details describe plant identities. The current API does not provide a clinical assessment or account deletion.

## Local setup

Install Java 21, Maven, PostgreSQL or Docker, Python 3.11, Node.js 20.19 or newer, and Flutter with the Android SDK as needed. Run each service in its own terminal. The full experience requires the model artifacts, a populated Qdrant collection, provider credentials and a working database.

### 1. Database and backend

Copy `.env.example` to `.env` at the repository root. Replace the example database password and JWT secret, and configure mail. Keep secrets out of Git. For local mail testing, use Mailpit on port 1025 and open its inbox at http://localhost:8025.

```sh
docker compose up -d postgres mailpit
mvn -f backend/pom.xml spring-boot:run
```

The public API is at http://localhost:8080/api/v1 and Swagger UI at http://localhost:8080/api/v1/swagger-ui/index.html. The environment template selects real AI and Knowledge clients. For isolated backend development, clear `SPRING_PROFILES_ACTIVE` to use mock clients. Set `AI_BASE_URL` and `KNOWLEDGE_BASE_URL` to the running service addresses when using real clients. The current AI endpoint uses multipart transport.

### 2. AI service

Create a Python 3.11 virtual environment and install the AI dependencies. From `ai-service/`

```sh
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8001
```

The service needs the production checkpoint, class mapping and the repository's shared plant registry. The internal endpoint is `POST /ai/analyze` with repeated multipart `images` and an optional `request_id`. The service returns JSON with base64 JPEG heatmaps. See the [AI API contract](docs/api/ai-api.md).

### 3. Knowledge service

Install the Python dependencies in a separate virtual environment. Set `GEMINI_API_KEY` for generation and translation, `GROQ_API_KEY` for transcription, and optionally `QDRANT_URL` and `QDRANT_API_KEY` for remote retrieval. Keep keys in the process environment or a private secret manager.

From `knowledge-service/`

```sh
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8002
```

The service uses the local `knowledge-base/qdrant_data` directory when no remote URL is configured. If the collection needs to be built, review `scripts/build_chunks.py` and `scripts/index_chunks.py` first. **The indexing script deletes and recreates the configured collection.** Run it only against a dedicated development index after confirming the target. See the [knowledge API](docs/api/knowledge-api.md).

### 4. Web

From `web/`, copy `.env.example` to `.env` and set `VITE_API_BASE_URL` to the public backend base URL ending in `/api/v1`.

```sh
npm install
npm run dev
npm run build
```

Allow the web origin in the backend CORS configuration. Vite variables are public build-time values and must not contain secrets.

### 5. Android

From `mobile/`

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-api-host.example/api/v1
flutter test
flutter analyze
```

Dart defines are compiled into the application. Flutter does not automatically load `.env`. See the [mobile guide](mobile/README.md) for release builds and Android configuration.

## API overview

All public paths below are relative to `/api/v1`. Authenticated requests use `Authorization: Bearer <access-token>`.

| Method | Path | Purpose |
| --- | --- | --- |
| POST | `/auth/register`, `/auth/verify-email`, `/auth/resend-verification` | Account verification |
| POST | `/auth/login`, `/auth/logout` | Session access |
| GET | `/auth/me` | Current account |
| POST | `/auth/forgot-password`, `/auth/verify-reset-otp`, `/auth/reset-password` | Password recovery |
| GET | `/plants`, `/plants/{plantId}`, `/plants/code/{plantCode}` | Search and inspect plant records |
| POST | `/identifications` | Upload repeated `image` parts and optional `plantPart` |
| GET | `/identifications`, `/identifications/{id}` | Saved identification history |
| POST | `/chat`, `/chat/voice` | Text or spoken question |
| GET | `/chat/sessions`, `/chat/sessions/{sessionId}`, `/chat/sessions/{sessionId}/messages` | Chat history |
| GET | `/languages` | Supported languages |

The [backend API](docs/api/backend-api.md), [voice guide](docs/api/voice-api.md), [chat memory](docs/api/chat-memory.md) and [shared schemas](shared/contracts/) describe request and response details. Internal AI uploads use `images`, while public uploads use `image`. An `UNKNOWN` result is a valid prediction outcome. Service unavailability is reported as an error.

## Contracts and data

`shared/constants/plant-classes.json` is the authoritative identity mapping. Keep plant IDs consistent across the model, database, knowledge index and clients. The canonical AI response contains `explanation.heatmaps` with 1-based image indexes, base64 JPEG data and media types. The backend also accepts older URL-based heatmaps. Public clients receive signed media URLs when storage is enabled.

The knowledge index contains source text and metadata. Review references and licensing before redistributing source documents. The index builder replaces its target collection, so back up or use a separate index for production data.

## Verification

```sh
python scripts/verify_repository.py
mvn -f backend/pom.xml test -Ddocker.api.version=1.44
cd ai-service
python -m pytest tests
```

GitHub Actions runs the repository checks, web build, Android analysis and tests, backend tests, vision tests and knowledge compilation. Android analysis reports informational diagnostics without failing the build. Backend integration tests require Docker for PostgreSQL Testcontainers. The Docker API version flag supports newer Docker engines. AI tests require the Python dependencies and, for model-dependent checks, the model artifacts. Run client checks from their respective directories. For end-to-end verification, exercise account verification, upload, unknown results, history, search, text chat, voice and playback through the public API.

## Deployment and security

The backend includes a [Render Blueprint](render.yaml) and [Docker Compose](docker-compose.yml) configuration. The AI Dockerfile expects the repository root as build context. Configure the knowledge service with its provider keys and Qdrant storage separately. The web app can be deployed as a static Vite build. Flutter produces Android release builds.

Use server-side secrets for database access, JWT and OTP signing, mail, B2 and model providers. Configure exact CORS origins and trusted proxies. B2 must be enabled for archived media and answer playback. A configured URL alone does not prove a hosted service is healthy. Verify migrations, provider access, storage, and signed URLs in the target environment.

## Team contributions

Person 1 built the vision and model pipeline. Person 2 built the public API, security, persistence and service orchestration. Person 3 built knowledge ingestion, retrieval, generation, language and voice capabilities. Person 4 built the web and Android clients. The [architecture](docs/architecture/system-architecture.md), [data flow](docs/architecture/data-flow.md) and [integration rules](docs/architecture/integration-rules.md) describe their boundaries.
