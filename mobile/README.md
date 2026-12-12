# DravyaSetu Android application

DravyaSetu is a native Flutter Android client for exploring medicinal plants. It provides account access, plant image identification, a searchable plant catalogue, saved identification history, and a source-grounded botanical knowledge assistant. The app connects to the DravyaSetu Spring Boot API; plant classification and assistant answers are produced by backend services, not by a model bundled in this APK.

This folder is the standalone mobile project. It does not contain or modify the web client. The Android application ID is `com.dravyasetu.mobile`.

## What is implemented

### Public pages and account access

- **Landing page:** explains the product and links to the catalogue, assistant, About page, sign-in, and account creation.
- **About page:** describes the product’s scope and limitations.
- **Sign-in:** submits credentials to the API, stores the returned bearer token with `flutter_secure_storage`, then loads the current user profile.
- **Create account and verification:** registration, email verification, and verification-code resend flows.
- **Password recovery:** request a reset code, verify it, and submit the reset token with the new password.
- **Protected routes:** the router sends signed-out users to sign-in and returns authenticated users to Home. It restores an existing token at startup and checks it with `/auth/me`. An authenticated `401` clears the stored token and returns the app to the signed-out state.
- **Profile:** displays account fields returned by the service and supports sign-out and the password-reset flow. Account editing and account deletion are not implemented because the current client/API contract does not provide those operations.

### Signed-in workspace

The workspace has five bottom-navigation destinations: **Home**, **Identify**, **Library**, **Ask**, and **History**. Navigation is managed by `go_router`; detail routes are pushed on top of the selected workspace page so Android Back can return to the preceding page.

- **Home:** shows the account greeting, shortcuts to Identify and Ask, supported-plant and identification counts, a language card, recent identification rows, and links to the library and activity history. Known plants use their common names when the plant record is available; unknown results are labeled “Unknown plant.”
- **Home language card:** displays `05` and the labels English, Hindi, Kannada, Tamil, and Telugu, as requested for the dashboard. This display is informational copy. It does not add Telugu to the backend assistant’s selectable languages. The full assistant uses languages returned by `GET /languages`, with English, Hindi, Kannada, and Tamil as its local fallback list. Telugu chat requires the backend language service and response generation to support Telugu.
- **Identify:** accepts photos from the camera or gallery, supports an optional plant-part selection, shows selected image previews, and submits the images to the identification API. Upload progress and API/validation errors are displayed in the form.
- **Camera capture:** uses the Android camera permission and the Flutter camera plugin. It supports camera switching and flash controls where the device permits them, handles app lifecycle changes, and returns the captured image to Identify. The workspace chatbot floating button is hidden while the native camera capture route is open and reappears when capture closes.
- **Identification result:** separates the match and confidence from the submitted-photo and visual-explanation evidence. It can show the common and scientific plant names, model version, warnings, alternative predictions, similar species, and field notes when those fields are returned. Tapping evidence opens a larger image viewer. Missing backend fields are not fabricated. Unknown results remain explicitly unknown.
- **Library:** searches the supported plant catalogue by the API’s search field. Search input is debounced; results show the names and regional-name fields supplied by the service. Selecting a result opens its detail page.
- **Plant details:** displays the common, scientific, canonical, shared-code, and regional-name fields returned by the plant endpoint, plus available catalogue imagery. The current plant API does not supply medicinal-use or safety content, so the screen does not invent it.
- **History:** loads newest identification records in pages of ten. Known records resolve plant IDs against the plant catalogue and show common names where possible; unknown records remain labeled “Unknown plant.” Opening a row loads its saved result and image links.
- **Assistant:** provides a full-screen chat workspace with conversation sessions, optional plant context, reply-language selection, text questions, spoken questions, source references, and playback of returned audio. Assistant text formats headings, bold text, bullets, and numbered lists for mobile reading; it is a small Markdown renderer for the formats returned by the service, not a full Markdown implementation.
- **Workspace mini assistant:** the floating chat button opens a compact assistant sheet with starter questions, text entry, send, and expand-to-full-assistant actions. It is separate from the full Assistant page.

### Android Back behavior

The Flutter shell sends the current route to `MainActivity` over the `com.dravyasetu.mobile/navigation` method channel. On Android 13 and newer, the activity registers a higher-priority native Back callback only while the current route is `/home`; that callback shows an **Exit DravyaSetu?** Yes/No dialog. On other routes, Flutter’s router handles Back so it can pop the current page. The legacy activity Back handler provides the Home confirmation on older Android versions.

### Visual system and shared components

The app uses Material 3 widgets with a botanical palette defined in `lib/app/app.dart`: warm canvas and paper surfaces, forest-green actions, sage labels, ink text, and restrained borders. `PageFrame` provides the shared scrollable page header, kicker, title, subtitle, profile shortcut, and content margins. Shared form fields, brand mark, message boxes, and detail rows live in `lib/shared/widgets/common.dart`. Identification and plant-result imagery is loaded from the API using cached network images; bundled SVG artwork and catalogue photo metadata live under `assets/` and `lib/features/plants/`.

## Project structure

```text
mobile/
├── android/                         Android application and Gradle configuration
│   └── app/src/main/
│       ├── AndroidManifest.xml      App label, network/camera/microphone permissions
│       └── kotlin/.../MainActivity.kt Native Home exit dialog and route channel
├── assets/images/                   Bundled botanical SVG artwork
├── lib/
│   ├── main.dart                    Flutter entry point and Riverpod scope
│   ├── app/app.dart                 Theme, auth state, route guards, workspace shell
│   ├── core/api.dart                Dio client, authentication, uploads, chat API
│   ├── core/models.dart             API response models and JSON mapping
│   ├── features/
│   │   ├── public/                  Landing and About pages
│   │   ├── auth/                    Sign-in, registration, verification, reset
│   │   ├── identification/          Home, image selection, camera, results, history
│   │   ├── plants/                  Catalogue, detail pages, photo metadata
│   │   └── assistant/               Full chat, mini assistant, profile
│   ├── shared/widgets/common.dart   Shared page, form, status, and detail widgets
│   └── features/screens.dart        Feature screen exports
├── test/                            Model and widget tests
├── pubspec.yaml                     Flutter package and dependency declarations
├── pubspec.lock                     Resolved app dependency versions
└── README.md                        This implementation and operations guide
```

Generated `build/` and `.dart_tool/`, local Android SDK paths, local environment files, emulator data, signing files, and local preview screenshots are excluded by `.gitignore`.

## Application architecture

- **Flutter and Dart:** Android UI and application logic are implemented in Dart. `main.dart` initializes Flutter bindings and starts a Riverpod `ProviderScope`.
- **State:** Riverpod provides the API client, authentication state, and camera-capture visibility. Feature screens own short-lived form, upload, paging, and conversation state.
- **Navigation:** `GoRouter` defines the public routes and a protected workspace `ShellRoute`. Route redirects depend on the asynchronously restored auth state. The shell maintains the five bottom-navigation destinations and hides the chatbot launcher on the full Assistant route and during camera capture.
- **HTTP:** `Api` in `lib/core/api.dart` uses Dio with JSON acceptance headers, bearer-token injection, configured timeouts, multipart upload support, and a shared error-message mapper. Authenticated `401` responses clear the stored token and notify auth state.
- **Secure storage:** the backend bearer token is written under the secure-storage key `dravya_token`. No API password or signing key is hard-coded in the app.
- **Models:** `lib/core/models.dart` maps user, plant, identification, per-image evidence, assistant-source, and chat-turn responses. Optional fields stay optional so incomplete backend responses can be rendered safely.
- **Native Android bridge:** `MainActivity.kt` registers the method channel used for current-route synchronization and displays the Home exit confirmation. The Flutter route bridge is kept in the workspace shell so the callback is enabled only for Home.

## Backend integration

The API base URL must include `/api/v1`. By default the app targets the public DravyaSetu API at `https://dravyasetu-backend.onrender.com/api/v1`. Mobile requests are made directly to the API over HTTPS; the app does not call the AI or knowledge services directly. Unlike a browser client, a native Android client does not use browser CORS enforcement.

| Feature | HTTP operation | Client behavior |
| --- | --- | --- |
| Sign in / current user / sign out | `POST /auth/login`, `GET /auth/me`, `POST /auth/logout` | Stores and sends the bearer token; sign-out clears local secure storage even if the server request fails. |
| Account registration | `POST /auth/register` | Sends the email and password; verification is a separate step. |
| Email verification | `POST /auth/verify-email`, `POST /auth/resend-verification` | Sends the email and one-time verification code, or requests another code. |
| Password recovery | `POST /auth/forgot-password`, `POST /auth/verify-reset-otp`, `POST /auth/reset-password` | Requests and verifies the reset code, then sends the reset token and new password. |
| Plant catalogue | `GET /plants`, `GET /plants/{plantId}` | Optional catalogue search query; plant detail uses the API plant identifier. |
| Plant identification | `POST /identifications` | Multipart request with repeated `image` fields, optional `plantPart`, bearer auth, upload progress, and an `Idempotency-Key`. |
| Identification history and detail | `GET /identifications?page=…&size=…&sort=newest`, `GET /identifications/{id}` | History uses newest-first pages; saved results load the returned evidence links. |
| Assistant text | `POST /chat` | Sends message, language, optional session and plant IDs, and the spoken-response preference. |
| Assistant voice | `POST /chat/voice` | Sends an `audio` multipart file (`audio/mp4`, M4A), automatic input-language selection, and the selected response language. |
| Chat sessions | `GET /chat/sessions`, `GET /chat/sessions/{id}/messages` | Loads recent sessions and their message history. |
| Assistant languages | `GET /languages` | Populates the full assistant's reply-language selector when the service returns values. |

### Identification upload validation

The client requires one to five non-empty JPEG, PNG, or WebP images. Each file is limited to 10 MiB and the combined upload is limited to 49 MiB. The selected plant part is optional. The client reports upload progress and supplies a unique idempotency key for each request. Image classification, confidence, alternative matches, and Grad-CAM/heatmap output depend on what the backend returns.

### API errors and service availability

The shared Dio error mapper prefers a backend error message and request ID when present. It gives a session-expired message for authenticated `401`s, a connectivity message for connection failures, and a receive-timeout message for slow responses. The deployed service may cold-start or enforce rate limits; those conditions can delay or reject otherwise valid requests. Retry only after checking whether the request already completed, especially for identification uploads.

## Dependencies

Direct runtime packages in `pubspec.yaml`:

| Package | Use in this app |
| --- | --- |
| `flutter_riverpod` | App and feature state/providers. |
| `go_router` | Public/protected routes and workspace navigation. |
| `dio` | JSON, multipart, progress, and error-aware HTTP requests. |
| `flutter_secure_storage` | Persistent bearer-token storage. |
| `camera` | Native camera preview, capture, switching, and flash controls. |
| `image_picker` | Multi-image gallery selection. |
| `permission_handler` | Camera permission request and denial handling. |
| `cached_network_image` | Remote plant, submitted-image, and visual-explanation imagery. |
| `flutter_svg` | Bundled SVG artwork. |
| `record` | Voice-question recording. |
| `audioplayers` | Playback of assistant audio returned by the API. |
| `url_launcher` | External API documentation and image-source links. |
| `uuid` | Identification idempotency keys. |
| `mime` | Detect image content types before upload. |

`flutter_test` and `flutter_lints` are development dependencies. `pubspec.lock` is included so app builds resolve the same tested package versions.

## Requirements

- Flutter stable with Dart **3.14 or newer** (the package constraint is `>=3.14.0 <4.0.0`).
- Android SDK and Android build tools for API 37, as required by the resolved Android plugins.
- Java/JDK 17 for Android compilation.
- A device or emulator running Android API 24 or newer. `CAMERA` and `RECORD_AUDIO` are requested only by the relevant features; camera hardware is declared optional.
- A reachable DravyaSetu API and a verified account for signed-in flows.

The app version is `1.0.0+1` in `pubspec.yaml`. The Android minimum SDK is 24; `compileSdk` is 37 and `targetSdk` follows Flutter's configured target (36 in the current SDK environment). The Gradle wrapper and Android/Kotlin plugins are pinned under `android/`.

## Configuration

`API_BASE_URL`, `CONNECTION_TIMEOUT`, and `RECEIVE_TIMEOUT` are Dart compile-time values. Defaults are the deployed `/api/v1` base URL, a 20-second connection timeout, and a 190-second receive timeout. `APP_ENV` in `.env.example` is informational and is not currently read by the client. `.env.example` documents the public values, but Flutter does not automatically load `KEY=value` files. Pass values using `--dart-define`; these values are compiled into the application and must never contain secrets.

```powershell
cd mobile
Copy-Item .env.example .env   # optional local reference; Flutter does not auto-load this file
flutter pub get
```

Run with the default public API configuration:

```powershell
flutter run
```

Run against a different API deployment or override timeouts:

```powershell
flutter run `
  --dart-define=API_BASE_URL=https://your-api-host.example/api/v1 `
  --dart-define=CONNECTION_TIMEOUT=20000 `
  --dart-define=RECEIVE_TIMEOUT=190000
```

Do not put account credentials, API private keys, or Android signing credentials in `.env`, `.env.example`, Dart defines, or source. Dart defines are embedded in the built app and are visible to its recipient.

## Run, test, and build

Connect an Android phone with USB debugging enabled or start an emulator, then run:

```powershell
flutter devices
flutter run --dart-define=API_BASE_URL=https://dravyasetu-backend.onrender.com/api/v1
```

Run the existing tests and static analysis:

```powershell
flutter test
flutter analyze
```

The current test suite covers unknown and known identification-response mapping, image/heatmap response mapping, the plant-part selector choices, and quick-assistant starter suggestions. It does not replace end-to-end checks against a live backend, camera hardware, account verification, or voice-provider configuration.

Build an installable release APK:

```powershell
flutter build apk --release `
  --dart-define=API_BASE_URL=https://dravyasetu-backend.onrender.com/api/v1
```

Output path:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install/update it using ADB:

```powershell
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

The current release build uses the Gradle debug signing configuration so it can be installed for evaluation. It is not an app-store signing setup. Before publishing, configure a private production keystore and signing properties outside source control; do not commit `.jks`, `.keystore`, or `key.properties` files. If Android refuses an update because an installed app has a different signing certificate, uninstall that old copy first; uninstalling removes its local app data.

## Git preparation and safe files

This app lives in the DravyaSetu team repository under `mobile/`; do not initialize a nested Git repository here. The mobile `.gitignore` excludes local `.env` files (while allowing `.env.example`), Flutter/Gradle output, Android machine-specific paths, signing files, emulator user data, and preview screenshots. Keep `pubspec.lock` under version control because this is an application.

From the team repository root, review the mobile changes before committing:

```powershell
# Run from the DravyaSetu repository root
git status --short
git diff --check
git check-ignore -v mobile/.env mobile/.emu-avd mobile/.emu-user mobile/build mobile/android/local.properties
```

Stage and commit the `mobile/` changes in the team repository, then push using the team's normal branch and remote workflow.

## Known boundaries

- Identification, species names, confidence, alternatives, and heatmaps are API/model results; this app is a client, not a botanical classifier.
- Assistant answers, returned citations, generated audio, and supported reply languages depend on the backend and its providers.
- Telugu appears in the Home language card's requested display list. Actual assistant support must be enabled and returned by the backend language service before it is available in the assistant selector.
- The catalogue endpoint currently supplies identity/name fields, not medicinal-use or safety guidance. The app does not infer those details.
- Treat image-identification output as an aid for exploration, not as medical advice or a substitute for expert identification.
- Physical camera quality, microphones, and hosted voice provider behavior cannot be fully verified with a virtual camera or without the deployed service.
