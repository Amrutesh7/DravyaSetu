# DravyaSetu

**AI-powered medicinal plant identification and knowledge assistance**

DravyaSetu is a student project that connects image-based plant identification with a searchable plant catalogue and a source-grounded knowledge assistant. It includes a responsive web client and a Flutter Android client. The platform is intended for educational exploration. Predictions and generated answers require independent verification and should not be used as medical advice or as proof that a plant is safe to consume.

## Repository status

The branches contain work from different team members. **The full stack is not yet integrated into `main`.** At the time of this review, main contains the web and mobile applications, shared contracts and architecture documentation. The substantive AI, backend and knowledge implementations are on the feature branches below. Empty files in the service directories on main are scaffolding.

| Branch | Contents |
| --- | --- |
| [main](https://github.com/Amrutesh7/DravyaSetu/tree/main) | React web, Flutter Android, shared contracts and architecture documentation |
| [develop](https://github.com/Amrutesh7/DravyaSetu/tree/develop) | Earlier shared-contract and directory scaffold |
| [contract-freeze](https://github.com/Amrutesh7/DravyaSetu/tree/contract-freeze) | Earlier contract baseline |
| [feature/person1-ai](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person1-ai) | Computer vision, inference, dataset tooling, model and evaluation artifacts |
| [feature/person2-backend](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person2-backend) | Spring Boot API, PostgreSQL migrations, security, service clients, deployment configuration and tests |
| [feature/person3-knowledge](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person3-knowledge) | Knowledge ingestion, retrieval, generation, translation and voice |
| [feature/person4-frontend](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person4-frontend) | Web and mobile clients, also present on main at review time |

The feature branches are independent snapshots. Their documentation and shared schemas can differ. Use the branch links to inspect the implementations and coordinate integration before treating a combined checkout as runnable.

## Integration review

[Draft PR #5](https://github.com/Amrutesh7/DravyaSetu/pull/5) consolidates the service implementations and clients with reconciled contracts, setup documentation and CI. Its [latest checks](https://github.com/Amrutesh7/DravyaSetu/actions/runs/50658965479) passed. The integration remains in review and has not been merged into main.

## Architecture

```text
React web / Flutter Android
           |
           v
    Spring Boot public API ---- PostgreSQL / Flyway
           |       |
           v       v
      AI service   Knowledge service
      FastAPI      FastAPI / Qdrant / language and voice providers
```

The clients send requests to Spring Boot. The backend authenticates users, validates requests, calls internal services and persists application data. AI owns visual inference. Knowledge owns retrieval and answer generation. PostgreSQL stores application records, while Qdrant serves the knowledge index. Optional private Backblaze B2 storage holds media and exposes expiring signed URLs through the backend.

Shared plant IDs connect predictions, catalogue records and retrieved knowledge. Request IDs help trace calls across services. An `UNKNOWN` prediction is a valid outcome and is distinct from an unavailable service.

## Implemented components

### Computer vision — Person 1

The AI branch contains a FastAPI inference service under `ai-service/`. Its pipeline checks image quality, preprocesses inputs, runs an EfficientNetV2-S classifier, applies confidence and unknown-detection logic, and constructs a structured response. The branch includes multi-image evidence handling, Grad-CAM output and visual embedding/similarity components. The backend calls `POST /ai/analyze`.

Dataset scripts cover source inventories, exact and perceptual duplicate audits, review and quarantine workflows, and preprocessing checks. The branch README reports 6,017 images across 34 classes for the initial dataset. The checked-in evaluation summary reports 602 correct predictions out of 612 processed images (98.37% accuracy). These are recorded results for that test set. They do not establish performance on arbitrary field images or unsupported species.

The model metadata identifies a PyTorch EfficientNetV2-S model with 34 classes and a 300-pixel input size. Model weights and the class mapping must be available to the inference process. See [AI setup and pipeline](https://github.com/Amrutesh7/DravyaSetu/blob/feature/person1-ai/ai-service/README.md) and [model metadata](https://github.com/Amrutesh7/DravyaSetu/blob/feature/person1-ai/ai-service/artifacts/models/model_metadata.json).

### Backend and persistence — Person 2

The backend branch contains the Java 21 Spring Boot application in `backend/`. It provides the public API under `/api/v1`, with Spring Security, JWT authentication, validation, centralized errors and request tracing.

- Account flows include registration, email verification and resend, login, logout, profile lookup and password recovery using one-time codes. Mail can use local SMTP or Brevo.
- Plant endpoints browse and search the catalogue and return details by ID or code.
- Identification accepts multipart images and optional plant-part metadata, calls the AI service, records results and exposes history. The backend supports idempotency keys and optional storage of image and heatmap evidence.
- Text and voice chat call the Knowledge service. Sessions and messages are persisted, with recent-message context and rolling summaries for longer conversations. Optional generated answer audio is stored in B2 and returned through signed playback URLs.
- Flyway migrations create and evolve users, plants, identifications, image records, authentication audit and verification data, chat sessions, summaries and audio references. Preserve migration history when upgrading an existing database.
- The branch includes health and OpenAPI support, rate limiting, configurable CORS, mock or real service clients, Docker Compose, a Render Blueprint and integration tests using PostgreSQL/Testcontainers.

See [backend setup](https://github.com/Amrutesh7/DravyaSetu/blob/feature/person2-backend/backend/README.md), [public API documentation](https://github.com/Amrutesh7/DravyaSetu/blob/feature/person2-backend/docs/api/backend-api.md) and [deployment checklist](https://github.com/Amrutesh7/DravyaSetu/blob/feature/person2-backend/docs/DEPLOYMENT_CHECKLIST.md).

### Knowledge and multilingual assistance — Person 3

The `knowledge-service/` branch implementation extracts and cleans source documents, maps content to plant IDs, chunks text and builds an indexed knowledge base. Scripts under `knowledge-service/scripts/` support preparation and indexing. The runtime embeds queries with an ONNX-backed MiniLM model through FastEmbed and searches Qdrant. Retrieval can restrict results to a selected plant or general knowledge.

The RAG generator uses retrieved passages and source metadata to generate cited answers through Gemini, with a configurable model fallback chain. The language layer translates questions and responses as needed. The service supports English, Hindi, Kannada, Tamil and Telugu. Voice input uses Groq Whisper for transcription and Edge TTS for speech output. Chat and audio endpoints also accept conversation context, and a separate endpoint supports summarization.

The service can use a local Qdrant data directory or a remote Qdrant instance configured with `QDRANT_URL` and, where needed, `QDRANT_API_KEY`. Configure provider keys through environment variables. See [knowledge implementation](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person3-knowledge/knowledge-service).

### Web and Android — Person 4

The web client in `web/` uses React, TypeScript, Vite and React Router. It includes public landing and About pages, account access and recovery, a signed-in workspace, identification uploads and results, searchable plant details, saved history, a full knowledge assistant and a floating mini assistant. The interface displays available confidence, alternatives, evidence, sources and audio from the API.

The Flutter client in `mobile/` targets Android. It provides corresponding account and workspace flows, camera and gallery capture, optional plant-part selection, upload feedback, result and evidence views, catalogue search, history, text and voice chat, and audio playback. It uses Riverpod, go_router, Dio and secure storage for the bearer token. Android back navigation and camera permissions are handled in the app.

Both clients depend on the backend for identification and knowledge. Missing response fields are presented as unavailable. Profile editing and account deletion are outside the current API contract.

See the [web guide](web/README.md) and [mobile guide](mobile/README.md) for detailed setup and deployment instructions.

## Getting started

### Web client on main

Install Node.js 20.19 or newer and npm. From the repository root

```sh
cd web
npm install
```

Copy `.env.example` to `.env` and set `VITE_API_BASE_URL` to a reachable backend URL ending in `/api/v1`. Then run

```sh
npm run dev
npm run build
```

The API must allow the browser origin through CORS. Vite embeds public environment values in the build, so never put secrets in `VITE_*` variables.

### Flutter Android client on main

Install Flutter, the Android SDK and JDK 17 for Android compilation. From the repository root

```sh
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-api-host.example/api/v1
flutter test
flutter analyze
```

The API URL and timeout values are compile-time Dart defines. Flutter does not automatically load `.env`. See the mobile guide for Android build instructions.

### Backend on the backend branch

Use Java 21, Maven, PostgreSQL and Docker for container-based integration tests. In a separate checkout of `feature/person2-backend`, configure the ignored environment file from the provided template. Supply a database password and a strong JWT secret. Configure mail delivery for verification and reset flows.

```sh
docker compose up -d postgres mailpit
cd backend
mvn spring-boot:run
mvn test
```

The local API base is `http://localhost:8080/api/v1`. Mailpit is available at `http://localhost:8025` when running the Compose services. The `real-ai` and `real-knowledge` Spring profiles select real service clients independently. Without each profile the corresponding mock client is used. Check `SPRING_PROFILES_ACTIVE` and environment settings before testing. The branch README describes the Docker API version option for newer Docker engines.

### AI and knowledge services on their branches

In a checkout of `feature/person1-ai`, use Python 3.11, install `ai-service/requirements.txt` in a virtual environment and ensure the model artifacts are present. From `ai-service/`

```sh
pip install -r requirements.txt
uvicorn app.main:app --port 8001
```

In a checkout of `feature/person3-knowledge`, install the knowledge dependencies in a separate environment, configure the provider credentials and ensure the Qdrant collection is available. From `knowledge-service/`

```sh
pip install -r requirements.txt
uvicorn app.main:app --port 8002
```

Configure the backend's `AI_BASE_URL` and `KNOWLEDGE_BASE_URL` to point to the intended services. These commands describe individual branch entry points. A combined local stack requires the integration work described below.

## API overview

| Method | Public path under `/api/v1` | Purpose |
| --- | --- | --- |
| POST | `/auth/register`, `/auth/verify-email`, `/auth/resend-verification` | Create and verify an account |
| POST | `/auth/login`, `/auth/logout` | Start or end a session |
| GET | `/auth/me` | Current account |
| POST | `/auth/forgot-password`, `/auth/verify-reset-otp`, `/auth/reset-password` | Password recovery |
| GET | `/plants`, `/plants/{plantId}`, `/plants/code/{plantCode}` | Catalogue and details |
| POST | `/identifications` | Submit multipart images using `image` and optional `plantPart` |
| GET | `/identifications`, `/identifications/{id}` | Identification history and details |
| POST | `/chat`, `/chat/voice` | Text or multipart audio question |
| GET | `/chat/sessions`, `/chat/sessions/{sessionId}`, `/chat/sessions/{sessionId}/messages` | Conversation history |
| GET | `/languages` | Supported languages |

Authenticated calls use `Authorization: Bearer <access-token>`. Consult the backend branch's [integration guide](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person2-backend/output/pdf) and controller definitions for exact fields, limits and errors. Service-to-service endpoints are internal to the application architecture.

## Shared contracts and integration

- `shared/constants/plant-classes.json` defines canonical plant identities. Keep IDs consistent across model mapping, database, knowledge documents and clients.
- `shared/constants/supported-languages.json` lists English, Hindi, Kannada, Tamil and Telugu. The backend language service and knowledge language configuration include all five. Client fallback lists may still contain four languages. Prefer the backend language endpoint.
- `shared/contracts/` contains JSON schemas for AI, identification, plants, knowledge, voice, memory and errors. `shared/sample-data/` provides example payloads.
- `docs/architecture/` explains boundaries and data flow. `docs/api/` and `docs/database/` contain contract and schema documentation.

The backend branch modifies several shared schemas, error codes and samples relative to main. The AI branch also changes the AI response schema. Reconcile these changes against actual request and response implementations before merging. Avoid replacing shared files wholesale with a branch copy. Check plant IDs, status values, multipart names, language codes and error handling across services.

## Configuration and deployment

The backend branch includes `docker-compose.yml` and `render.yaml`. Compose provides PostgreSQL, Mailpit and the backend; the real AI and Knowledge services may be remote. The Render configuration uses external services and environment secrets. The client READMEs describe static web deployment and Android builds.

Keep database credentials, JWT and OTP secrets, mail credentials, storage keys and model-provider keys in server-side environment settings. Configure exact allowed frontend origins. B2 must be enabled and configured for persistent media and playable generated audio. Hosted service availability, provider quotas and cold starts can affect requests. Check deployment readiness and live provider configuration before relying on hosted URLs.

## Verification and remaining integration work

1. Bring the feature implementations together in a dedicated integration branch. Review shared-contract differences and preserve the frontend and backend changes. Do not assume a clean Git merge proves wire compatibility.
2. Run backend tests against PostgreSQL, AI tests in the AI environment, and client builds and Flutter tests. Validate knowledge indexing and retrieval with the configured Qdrant collection.
3. Exercise registration and verification, login, image upload, unknown results, history, catalogue search, text chat, voice transcription and audio playback through the public API. Check failures and service outages as well as successful responses.
4. Verify deployed service URLs, credentials, CORS, migrations and signed media access in the target environment. The existence of deployment configuration does not establish that live integrations have passed.

## Project documentation

- [System architecture](docs/architecture/system-architecture.md)
- [Data flow](docs/architecture/data-flow.md)
- [Service boundaries](docs/architecture/service-boundaries.md)
- [Integration rules](docs/architecture/integration-rules.md)
- [Shared schemas](shared/contracts/)
- [Backend deployment material](https://github.com/Amrutesh7/DravyaSetu/tree/feature/person2-backend/docs)

The project is developed collaboratively across AI, backend, knowledge and frontend responsibilities. Branch documentation records the implementation details and handoffs for each area.
