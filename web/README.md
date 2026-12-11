# DravyaSetu Web Application

DravyaSetu is a browser based medicinal plant exploration prototype. It brings plant image identification, a supported plant catalogue, saved results, and a source grounded knowledge assistant together in one signed in workspace. This repository contains the frontend; identification and botanical answers come from the configured Spring Boot API.

## Project contribution and implementation

The work in this prototype is the frontend application and its integration with the supplied backend contract. The React interface presents backend results and available evidence, manages the user interaction flows, and communicates with the API. It does not run plant identification or generate botanical claims in the browser.

The application is built with React 18, TypeScript, Vite 8, React Router, and Lucide icons. The UI uses a responsive workspace shell with left navigation, account access, page-level content, and consistent botanical visual styling. The frontend is organized into the application, API services, shared types, styles, and static public assets.

### User flows and pages

Public pages include the landing page, About, registration, sign in, email verification, and password recovery. Protected workspace routes include:

- **Overview:** workspace introduction, supported-plant count, recent identification activity, and shortcuts into exploration flows.
- **Identify a plant:** image upload (up to five images in the interface), optional plant-part selection, and submission to the backend.
- **Identification results and history:** current and saved identification results, confidence and model data when supplied, image evidence, thumbnails for multiple submitted images, and Grad-CAM viewing when a corresponding heatmap is returned. The UI distinguishes an overall combined prediction from per-image predictions and does not invent missing data.
- **Plant library and details:** searchable catalogue using common, scientific, regional names, or plant identifiers, with identity details supplied by the API.
- **Knowledge assistant:** conversation history, plant and language selection, text and voice questions, source display, and spoken audio when returned by the service. Assistant answer text is rendered into readable paragraphs, emphasis, and lists. Each assistant response and its sources are grouped in a softly tinted response card.
- **Workspace mini assistant:** a floating launcher appears on workspace pages except the full Knowledge Assistant page. Its mini chat sends questions through the existing chat API, displays the user question and a formatted answer, and provides close and expand controls. Expand opens the full Knowledge Assistant.
- **Profile:** displays account details available from the API; unsupported account edits and deletion are not represented as working controls.

### API integration and trust boundaries

`src/services/api.ts` is the shared HTTP layer. It reads `VITE_API_BASE_URL`, sends bearer authorization when needed, parses API errors, handles request timeouts, and signals expired authentication. `src/services/auth.ts` and `src/services/features.ts` contain the authentication and feature API calls. `src/types/api.ts` defines the frontend's API data types.

The frontend expects the public API base URL to end in `/api/v1`. Authentication uses the backend bearer token and browser local storage; the application has no refresh-token flow. CORS must allow the deployed frontend origin. The frontend presents returned predictions, confidence, identifiers, sources, warnings, image links, and audio only when the backend provides them. See the project integration guide and backend documentation for service-specific contract and deployment details.

### Current scope and limitations

- Plant identification is performed by the configured backend model/service.
- Botanical answers and references come from the knowledge service; AI assistance is not medical advice.
- Saved history may expose less detail than a fresh response. Alternative predictions, warnings, or image-quality observations are shown only when available.
- Plant details expose the identity/name fields supported by the current API. Profile editing and account deletion are not supported by the present backend contract.
- Hosted voice-provider and object-storage readiness must be confirmed in the backend deployment; a working local integration does not guarantee the hosted provider configuration is complete.

## Requirements

- Node.js 20.19 or newer (required by Vite 8).
- npm.
- A reachable DravyaSetu Spring Boot API and a valid account for signed-in flows.

## Run locally

From this `web` directory:

```powershell
npm install
Copy-Item .env.example .env
```

Set `VITE_API_BASE_URL` in `.env` to the API base ending in `/api/v1`. The checked-in `.env.example` contains the current hosted API address as a starting value; replace it if your deployment uses a different backend.

```powershell
npm run dev
```

Vite prints the local URL. To create and preview a production build:

```powershell
npm run build
npm run preview
```

## Production deployment

This frontend can be deployed as a static Vite site on Vercel or Render Static Sites. The repository is already connected to the Git remote `https://github.com/Amrutesh7/dervyafrontend.git`.

### Build settings

| Setting | Value |
| --- | --- |
| Root directory (when importing the parent repository) | `web` |
| Install command | `npm install` |
| Build command | `npm run build` |
| Output / publish directory | `dist` |
| Required build environment variable | `VITE_API_BASE_URL` set to the public backend URL ending in `/api/v1` |

`VITE_API_BASE_URL` is embedded in the client build, so set it in the hosting service before building and redeploy after changing it. Never put credentials or private API secrets in `VITE_*` variables; browser-visible variables are public. Configure backend CORS to allow the final HTTPS frontend origin. Configure SPA fallback/rewrite behavior so direct loads and refreshes of paths such as `/assistant`, `/plants`, and `/identifications/:id` serve `index.html`.

For Vercel, import the existing GitHub repository and use the settings above. For Render, create a **Static Site** from the repository, set its root to `web`, use the build and publish values above, and add a rewrite from `/*` to `/index.html` with status `200` if the host does not already provide SPA fallback.

## Before pushing and deploying

1. Review `git status` and the staged diff; commit the intended source and documentation changes.
2. Do not stage `.env` or any real credentials. `.env.example` is safe to commit only while it contains public, non-secret defaults.
3. Run `npm run build` and confirm it succeeds.
4. Configure `VITE_API_BASE_URL`, backend CORS, and SPA fallback in the hosting service.
5. After deployment, test registration/sign-in, a supported API-backed page, identification if the backend is available, chat, and direct refresh of nested routes.

## Git ignore policy

`.gitignore` excludes local environment files, dependency folders, build output, Vite/hosting caches, logs, and TypeScript build metadata. Keep machine-specific or secret values in `.env.local`/`.env.production.local`; commit only `.env.example` with non-secret configuration names and defaults.
