# DravyaSetu

**An AI assisted medicinal plant identification and knowledge platform**

DravyaSetu brings plant image recognition and plant knowledge into one place. A person can photograph a plant, receive a preliminary identification with visual evidence, explore the supported plant catalogue, then ask a follow up question and see the sources behind the answer. The platform is available as a browser based web app and a native Android app.

The project addresses two connected challenges. Identifying a medicinal plant by sight can be difficult when species look alike or the photograph is unclear. Reliable information about a plant can also be difficult to find and understand. DravyaSetu combines a computer vision pipeline with a searchable, source grounded knowledge assistant, and presents both through a shared application API.

This is an educational and research prototype. A model prediction is not a botanical confirmation. The catalogue and assistant are not a clinical service, and an answer does not establish that a plant is safe to use. Verify important identifications and consult qualified professionals for health decisions.

## What a user can do

1. **Create and access an account.** Register with an email address, verify it, sign in, and recover a forgotten password.
2. **Identify a plant.** Select one or more photos from a gallery or capture them with the Android camera. Choose a plant part when relevant and submit the images for analysis.
3. **Review the result.** See whether the prediction is known or unknown, its confidence, the model version, alternative matches, similar species, and available Grad CAM evidence. A low confidence or unsuitable image can result in an unknown answer instead of a forced plant name.
4. **Explore the plant library.** Search supported plant records and open a plant identity with common, scientific, and regional names when supplied.
5. **Ask a follow up question.** Start a text conversation or submit a spoken question. Choose a supported language, optionally provide plant context, review the answer and its source records, and play generated audio when available.
6. **Return to previous work.** Browse identification history and chat sessions associated with the signed in account.

The React web interface and the Flutter Android client implement these flows against the same public backend. They present information returned by the services and do not run the plant classifier or generate botanical answers on the device.

## How the system works

A user interacts with the web or Android application. The Spring Boot API is the public entry point. It authenticates the request, checks its inputs, calls the appropriate internal service, and stores application records. The AI service analyzes images. The Knowledge service retrieves plant information, prepares an answer, and handles language and voice processing.

```mermaid
flowchart TD
    U[Person using DravyaSetu] --> W[React web]
    U --> M[Flutter Android]
    W --> B[Spring Boot API]
    M --> B
    B --> DB[(PostgreSQL and Flyway)]
    B --> AI[AI service<br/>FastAPI and PyTorch]
    B --> K[Knowledge service<br/>FastAPI and RAG]
    AI --> REG[Shared plant registry]
    K --> Q[(Qdrant knowledge index)]
    K --> G[Gemini answer generation]
    K --> V[Whisper transcription and Edge TTS]
    B -. optional private media .-> S[Backblaze B2]
```

The services have clear responsibilities.

| Part | What it does |
| --- | --- |
| Web and Android | Account screens, image capture and upload, result views, plant search, history, chat, language choice, and audio playback |
| Spring Boot API | Public REST API, authentication and authorization, request validation, orchestration, persistence, rate limits, and consistent error responses |
| AI service | Image quality screening, preprocessing, plant classification, confidence and unknown handling, multi image evidence fusion, similarity results, and Grad CAM |
| Knowledge service | Plant content ingestion and indexing, semantic retrieval, grounded answer generation, multilingual processing, transcription, speech synthesis, and chat summarization |
| PostgreSQL | User accounts, plant master records, identifications, images and heatmap references, chat sessions, messages, and summary metadata |
| Qdrant | Vector search over prepared plant knowledge passages |
| Backblaze B2 | Optional private archive for uploaded images, heatmaps, and generated answer audio |

Shared plant identifiers join a visual prediction to a catalogue entry and plant specific knowledge. Request IDs are passed between services to help trace a request through logs. An unknown identification is a valid result. A service outage is a separate error.

## Project work by the team

The team divided the project into four connected responsibilities. The result is one application workflow, with each person contributing a service or client that fits a shared contract.

### Person 1 — Dataset preparation and computer vision

The AI work began with a curated image dataset for 34 supported medicinal plant classes. The branch documentation reports 6,017 images in total, divided into 4,793 training, 612 validation, and 612 test images. Dataset scripts support source inventory, class organisation, duplicate audits, visual review, image preprocessing checks, and evaluation. Exact duplicates are checked with hashes, while perceptually similar images are reviewed with perceptual hashing.

The inference model is EfficientNetV2-S, implemented with PyTorch and adapted to the shared plant registry. Its pipeline screens image quality, prepares the image for the model, produces ranked predictions, and applies confidence and unknown detection. The response can represent an unknown result when an image is unclear or does not sufficiently match a known class.

For multiple photos, the pipeline combines evidence into a single observation. It also provides similar species and Grad CAM heatmaps that show image regions associated with a prediction. The checked in evaluation summary records 602 correct classifications among 612 test images, an accuracy of 98.37 percent for that evaluation set. This is a measured result on the documented test data. It does not predict accuracy for every field image or unsupported species.

Relevant code and artifacts are under [ai-service](ai-service/README.md). The public boundary between the model and backend is described in the [AI API contract](docs/api/ai-api.md).

### Person 2 — Backend, authentication, and application data

The backend is the application core connecting the clients to AI and Knowledge. It is a Java 21 Spring Boot service with a public API under `/api/v1`.

Account work covers registration, email verification, verification resends, login, logout, profile lookup, and password recovery. JWT authentication and role checks protect signed in routes. The service validates incoming requests, applies rate limits, assigns request identifiers, and maps internal service errors into a consistent public error format.

For an identification request, Spring Boot validates the account and image uploads, forwards the images to AI, validates the returned prediction, and records the result. Idempotency keys help avoid duplicate records when a client retries. It exposes saved identification history and preserves available alternatives and explanation data. With object storage enabled, private images and heatmaps are archived and returned through expiring signed URLs.

For chat, the backend forwards text or audio to Knowledge and persists conversation sessions and messages. It maintains recent message context and rolling summaries for longer chats. When audio generation is requested, returned audio is decoded and stored privately, then made available through an expiring playback URL.

PostgreSQL schema changes are tracked through Flyway migrations V1 to V28. The backend also includes OpenAPI documentation, health endpoints, integration tests, Docker Compose support, and a Render deployment blueprint. See [backend setup](backend/README.md), the [database schema](docs/database/schema.md), and the [public API reference](docs/api/backend-api.md).

### Person 3 — Knowledge, RAG, language, and voice

The Knowledge service turns source material into passages that can be searched when a question arrives. The preparation scripts extract documents, clean text, map content to plant identities, divide it into chunks, and index those chunks. The checked in knowledge base includes plant specific content and general references such as WHO material and the Ayurvedic Pharmacopoeia.

At runtime, FastEmbed uses a MiniLM sentence embedding model to represent a question. Qdrant retrieves relevant passages. Retrieval can use a selected plant ID or search across the supported collection. The Gemini based answer generator uses retrieved context and prepares source metadata for the response. This grounding lets the application show references alongside an answer.

The service supports English, Hindi, Kannada, Tamil, and Telugu. It can translate a question into English for retrieval and generation, then return the answer in the requested language. Groq Whisper handles speech to text. Edge TTS generates spoken answers. The service also accepts conversation context and provides summarization for the backend's rolling chat memory.

The Knowledge implementation and indexing tools live in [knowledge-service](knowledge-service/README.md). Its service boundary is documented in the [Knowledge API contract](docs/api/knowledge-api.md).

### Person 4 — Web and Android applications

The frontend work turns the service contracts into the experience people use. The web client is built with React, TypeScript, Vite, and React Router. It includes public landing and About pages, account access and recovery, and a signed in workspace with overview, identification, history, plant library, plant details, profile, and knowledge assistant pages. A compact assistant can be opened from workspace screens.

The Android client is built with Flutter. It provides matching account, library, identification, history, and assistant flows, and adds native camera capture as well as gallery selection. Both clients support multiple image uploads, display available results and evidence, and handle loading, validation, and service errors. Text and voice conversations can include plant context, show sources, and play returned audio.

The apps use the public Spring Boot API rather than accessing the model service, knowledge index, or database directly. See the [web guide](web/README.md) and [Android guide](mobile/README.md).

## Plant identification in more detail

The public identification endpoint accepts up to five images in a request. The backend forwards them to the internal AI endpoint as ordered `images` parts. An optional `plantPart` value is retained as application metadata.

AI processing includes:

- File and decoded image checks, including supported format, size, and image dimensions
- Image quality checks and preprocessing for the classifier
- Prediction across the 34 registered classes
- Confidence and unknown detection
- Evidence fusion when several images describe the same observation
- Similar species and Grad CAM generation when the pipeline can provide them

The backend maps the internal AI response to the public identification response, saves the record, and returns available image evidence. If the model returns `UNKNOWN`, the public plant ID is null. A service failure is reported separately from a successful unknown prediction.

The identity list is in [shared/constants/plant-classes.json](shared/constants/plant-classes.json). Keep the identifiers in the model mapping, backend plant table, knowledge index, and clients aligned.

## Knowledge assistant in more detail

The text chat flow sends a question, selected response language, optional plant ID, and session ID from the client to the backend. The backend reconstructs conversation context from saved messages and any rolling summary, then calls Knowledge. Knowledge searches the relevant Qdrant content and returns an answer, response language, and source records. The backend stores the user and assistant turns and returns the public response.

For voice chat, the client uploads a recording. Knowledge transcribes it, processes the question using the same retrieval and answer flow, and can synthesize the answer. The backend stores the transcript as the user turn and can archive generated audio for playback. Voice input and output depend on external provider access and configured storage.

This is an information and exploration tool. The source registry can identify records whose bibliographic details still need verification. Users should inspect references and independently verify important claims.

## Repository map

```text
.
├── ai-service/       Person 1 image quality, inference, model, and evaluation
├── backend/          Person 2 Spring Boot API and database integration
├── docs/             Architecture, API, database, and deployment documentation
├── knowledge-service/ Person 3 ingestion, RAG, multilingual and voice service
├── mobile/           Person 4 Flutter Android application
├── shared/           Plant IDs, languages, API schemas, and sample payloads
├── web/              Person 4 React web application
├── docker-compose.yml
└── render.yaml
```

The root README describes the complete product. Component READMEs and API documents provide implementation and setup detail for each area.

## Main API routes

All routes below are relative to the public base `/api/v1`. Signed in requests use a bearer access token.

| Method | Route | Purpose |
| --- | --- | --- |
| POST | `/auth/register`, `/auth/verify-email`, `/auth/resend-verification` | Create and verify an account |
| POST | `/auth/login`, `/auth/logout` | Start and end authenticated access |
| GET | `/auth/me` | Read the current account profile |
| POST | `/auth/forgot-password`, `/auth/verify-reset-otp`, `/auth/reset-password` | Recover account access |
| GET | `/plants`, `/plants/{plantId}`, `/plants/code/{plantCode}` | Search and view plant records |
| POST | `/identifications` | Submit plant photos |
| GET | `/identifications`, `/identifications/{id}` | View saved identification history |
| POST | `/chat`, `/chat/voice` | Ask a text or spoken question |
| GET | `/chat/sessions`, `/chat/sessions/{sessionId}`, `/chat/sessions/{sessionId}/messages` | Browse saved conversations |
| GET | `/languages` | Read supported assistant languages |

See [backend API documentation](docs/api/backend-api.md) and [voice API documentation](docs/api/voice-api.md) for detailed request and response formats.

## Running the prototype

The web and Android clients need a reachable Spring Boot API. A complete local experience also needs the AI model artifacts, a populated Qdrant collection, and the relevant provider credentials. Follow the component instructions for each service.

### Backend and local supporting services

Use Java 21 and Maven. Copy the root `.env.example` to `.env` and set a database password and JWT secret. Configure mail for account verification, or use the included Mailpit service during local development.

```sh
docker compose up -d postgres mailpit
mvn -f backend/pom.xml spring-boot:run
```

The API is served at `http://localhost:8080/api/v1`. Swagger UI is at `http://localhost:8080/api/v1/swagger-ui/index.html`. Mock clients are available when the real AI or Knowledge Spring profiles are not selected.

### AI service

Use Python 3.11, create an isolated environment, and make sure the required model checkpoint and class mapping are present.

```sh
cd ai-service
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8001
```

### Knowledge service

Use a separate Python 3.11 environment. Configure `GEMINI_API_KEY` for generation and translation, `GROQ_API_KEY` for transcription, and Qdrant settings when using a remote index.

```sh
cd knowledge-service
pip install -r requirements.txt
uvicorn app.main:app --host 127.0.0.1 --port 8002
```

The local Qdrant path is used when no remote `QDRANT_URL` is configured. Review the indexing script before running it because it recreates the selected collection.

### Web client

Set `VITE_API_BASE_URL` in `web/.env` to the backend URL ending in `/api/v1`.

```sh
cd web
npm install
npm run dev
```

### Android client

Flutter reads build settings through Dart defines. It does not automatically load `.env`.

```sh
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-api-host.example/api/v1
```

More detailed setup, build, and deployment notes are in [web/README.md](web/README.md), [mobile/README.md](mobile/README.md), and [backend/README.md](backend/README.md).

## Important project boundaries

- The classifier covers the 34 registered classes. A plant outside those classes may be returned as unknown.
- The image quality checks are preliminary screening for inference. The project does not measure chemical composition or certify medicinal quality.
- Catalogue identity and regional names do not by themselves constitute treatment or dosage guidance.
- Generated answers depend on retrieved documents and external services. Citations are provided to help users trace information, and some source records may need bibliographic verification.
- Live provider configuration, object storage, and deployment readiness must be checked in the environment where the system runs.

## Further reading

- [System architecture](docs/architecture/system-architecture.md)
- [Data flow](docs/architecture/data-flow.md)
- [Service boundaries](docs/architecture/service-boundaries.md)
- [Integration rules](docs/architecture/integration-rules.md)
- [Shared request and response schemas](shared/contracts/)
- [Frontend and mobile integration guide](output/pdf/DravyaSetu_Frontend_Integration_Guide.pdf)
