# DravyaSetu deployment checklist

Last updated: 2026-11-30. Target: Render backend, Neon Free PostgreSQL,
private Backblaze B2 storage, Modal AI and real Knowledge service. No custom domain yet.

## Rules for continuing this work

Read this file before continuing deployment work. Keep every unfinished item in
the open list until its acceptance checks pass. Then move it to Verified with
the verification date and evidence; never delete unfinished work or treat merely
written configuration as a successful deployment. Never put credentials here.

## Open work

- [ ] D16 Deploy voice input and playable output. Local implementation is complete;
  Render/Neon have not been modified. Deploy the updated code and let Flyway apply
  V27/V28 as needed. Keep `real-knowledge` active and B2 enabled with existing keys.
  Public `/api/v1/chat/voice` forwards the original recording to provider
  `/api/v1/chat/audio`, uses the same session/rolling memory as text chat, and
  returns decoded answer audio through private signed B2 URLs. Verify the hosted
  microphone/upload, first/follow-up session, transcript/answer and actual browser
  playback/history renewal. Input/output defaults are 10 MiB; voice audio generation
  defaults true. No new secret is required. Current frontend instructions are in
  `docs/api/voice-api.md`, superseding the older PDF's voice-pending section.
- [ ] D15 Deploy rolling chat memory and verify the real summarizer. The local
  implementation and additive V27 migration are complete; Render/Neon have not
  been updated by this work. Defaults: 14 unsummarized individual messages or
  approximately 2000 estimated tokens, keeping six recent messages and requesting
  a 500-token summary. Frontend routes and payloads are unchanged.
  Provider OpenAPI confirms `/api/v1/chat/memory/summarize` and structured chat
  `conversation_context`. Two synthetic live summary calls returned 503; the
  diagnostic response explicitly reports `LLM_UNAVAILABLE` / "The summarization
  service is temporarily unavailable." Request ID:
  `summary-diagnostic-5bc75217f4524ea09dd39ce57f20e20c`.
  Person 3 must resolve summarizer availability. Then deploy the updated backend,
  let Flyway apply V27, and verify a real summary is stored and reused on the
  same session. Keep this open until the provider and deployed flow both succeed.
  No application messages, Neon data or B2 objects were used/changed by these checks.
- [ ] D14 Resolve Neon Console table browsing (2026-11-27). Confirmed Console
  selection is project `still-bird-71858473`, branch `br-curly-cloud-bixcg60t`
  (`production`), database `dravya_setu`, role `neondb_owner`, and the same
  `ep-dawn-rain-bi0p2m8e` endpoint used by the backend. No IP restrictions are set.
  Direct read-only PostgreSQL checks found 13 public tables, 34 plants and V26;
  zero users follow the user's intentional reset. The Console Tables page still
  reports Failed to fetch (latest observed error ID
  `636b6580ac184ce389aac44c08fff73e`). Opening the exact compute hostname in the
  in-app browser failed with `net::ERR_NAME_NOT_RESOLVED`, independently confirming
  a browser DNS failure. Changing networks and signing out/in did not resolve it.
  Next: select a working Secure DNS provider in the user's browser and retry Tables.
  If it persists, provide the error ID and project/branch IDs to Neon support.
  Keep open until the Tables page actually lists the schema; no database reset,
  migration rerun, system DNS change or provider security change was performed.
- [ ] D07 Create Brevo account, verify sender address, obtain API key, configure
  `MAIL_PROVIDER=brevo`, `BREVO_API_KEY`, `MAIL_FROM`, `MAIL_ENABLED=true` on Render.
  Verify actual delivery and register/verify/reset flows in a real inbox.
  Account/API authentication, active sender, one HTTP-accepted test email and inbox
  arrival confirmed by the user are complete. Render settings and hosted auth
  flows remain pending; do not send more emails without authorization.
- [ ] D09 Configure exact React browser origins when supplied; verify preflight,
  login and uploads from a browser. Native Flutter clients are not subject to browser
  CORS; Flutter Web is. Confirm proxy trust without trusting all forwarding headers.
  Local files now allow localhost:5173 and localhost:3000; obsolete custom-domain
  settings were removed. Real HTTP preflight passes locally. Hosted browser flows
  and the teammate's eventual deployed origin remain pending.
- [ ] D10 Existing local B2 settings are present; verify bucket privacy, endpoint,
  region, scoped application key and permissions before enabling on Render. Set
  `B2_STORAGE_ENABLED=true` only when complete. Test upload, signed GET and cleanup
  with a disposable test object. Verify frontend image/heatmap display.
  A 2026-11-30 test using the actual Java audio/storage services uploaded a
  disposable decoded MP3: signed GET returned 200 with byte-identical audio/mpeg,
  anonymous GET returned 401, and deletion was confirmed. This establishes basic
  media upload/playback/privacy/cleanup; scoped-key review and hosted frontend
  image/heatmap/audio acceptance remain pending.
- [ ] D11 Configure B2 CORS for exact browser origins if fetch/canvas access is used;
  allow GET/HEAD only for the current backend-upload workflow. Keep the bucket private.
- [ ] D12 Verify the real AI and Knowledge request/response paths in staging.
  AI moved to `https://a760-st--dravyasetu-ai-fastapi-app.us-east.modal.run`;
  set that exact base host in the existing Render backend's `AI_BASE_URL`, keep
  `AI_IDENTIFY_PATH=/ai/analyze` and `AI_IMAGE_TRANSPORT=multipart`, and deploy
  the updated code. Modal expects internal `images` parts, while the public
  backend continues accepting `image` parts. Local/live-client verification is
  recorded below; hosted identification with B2 remains pending.
  Voice input and TTS are implemented locally; hosted acceptance is tracked in D16.
  Knowledge diagnostics: direct HTTP requests for PLANT_003/PLANT_033 returned 200
  and passed the shared schema; the actual standalone Java client succeeded in
  23.7 seconds. A deployed backend request reproduced 503 after 90.6 seconds,
  consistent with its configured read deadline. Exact runtime cause is awaiting
  Render logs; do not claim a contract mismatch or confirmed cold start. The
  diagnostic request ID is chat-diagnostic-2799260998a94a09b613126ec24f2af4.
  The user is on the correct runtime Logs page but sees startup output only.
  Added call-start/completion, status/timing, network-category and response-error
  logs plus a handler-level request-ID warning. These diagnostics still need
  deployment; do not mark the actual Knowledge integration fixed by logging alone.
- [ ] D13 Run final deployed smoke tests: health, registration, email verification,
  login, plant browse/detail, identification, B2 URLs, chat, ownership/history,
  reset, logout. Share HTTPS API URL, Swagger and API documentation with teammate.
  Hosted health, languages and Swagger now return 200; authenticated/provider
  workflows remain pending.
  Registration testing exposed an HTTP-generated Swagger server URL and rejection
  of the HTTPS service origin. The local fix uses a relative OpenAPI server and
  the exact `RENDER_EXTERNAL_URL` CORS origin. Keep hosted Swagger registration
  and inbox verification open until the fix is deployed and the user retries.
  Typo-tolerant plant search is implemented and tested locally; verify `tulsi`
  finds `PLANT_033` on the hosted service after deploying that change.

## Verified

- [x] Local voice/audio integration (2026-11-30): inspected the new multipart
  provider schema; a synthetic spoken request returned 200 with transcript,
  grounded answer/sources and base64 MP3. Decoded audio was valid (462096 bytes,
  77.016 seconds). The Java client forwards bytes/filename/MIME unchanged and sends
  backend-owned JSON-string context. Voice transcripts and text turns share memory.
  The backend validates/decode-limits output, uploads the binary to private B2 and
  returns signed URLs instead of base64. V28 stores nullable assistant audio keys
  and metadata; original messages and V27 summaries are preserved. History signs
  fresh URLs. Cleanup protects uncertain commits and removes known rollback orphans.
  All 250 tests passed with zero failures/errors/skips; packaging succeeded.
  Tests cover upload integrity, ASR metadata, language/session fields, ownership,
  decoding, storage failures, rolling voice memory, V27-to-V28 upgrade, constraints
  and rollback. The actual Java decode/B2 path also passed private signed playback
  and confirmed test-object deletion. No Neon application data or user recording
  was used or changed. Deployment remains D16.
- [x] Local rolling chat memory (2026-11-28): verified the current Knowledge
  OpenAPI, added typed chat-context/summary contracts and a real summary client,
  and replaced prepended prompts with a separate summary/recent-message object.
  V27 stores session summary text, coverage cursor/count, token count and timestamp.
  Original messages remain intact. Summary HTTP runs outside database transactions;
  short owner-scoped transactions reject stale/conflicting cursors. Failure keeps
  the old memory and allows chat to continue. Bounded batches let old sessions
  catch up without unbounded remote requests per turn. All 220 tests passed,
  zero failures/errors/skips, and the backend packaged successfully. Tests include
  populated V26-to-V27 upgrade, rolling merges, persistence, invalid metadata,
  ownership, concurrent writers and database rollback. Compose configuration and
  three internal schema/example checks passed. Hosted acceptance remains D15.
- [x] Modal AI integration (2026-11-27): replaced the old AI deployment URL in
  active application/Compose/Blueprint/example/private environment settings and
  integration documentation. Verified Modal's public OpenAPI and healthy response.
  Changed internal multipart uploads to repeated `images`, with file order,
  filenames, MIME types and request IDs preserved. `plantPart` remains frontend
  metadata; it is not sent as an undeclared Modal input. All 193 tests passed.
  A live two-image request through the actual Java client completed in 5.9 seconds,
  reported image_count=2 and returned two valid JPEG heatmaps. A live single-image
  request returned 200 and raw JSON passed the shared AI response schema. Synthetic
  test images returned the valid UNKNOWN result; this verifies integration, not
  classification accuracy. No Neon or B2 data was changed by these smoke checks.
  The ignored `.env`, `backend/.env` and `.env.render` are updated with private
  permissions retained. Existing Render environment values still need updating.
- [x] Local plant search improvement (2026-11-23): added ranked literal matching
  across plant codes, identifiers and common/scientific/regional names. Queries
  with no direct matches use a conservative, five-result typo fallback for the
  current 34-plant catalogue. Short queries and shared-ID corrections are excluded
  from fuzzy matching; canonical identities, API response shapes and migrations
  are unchanged. All 192 tests passed, including PostgreSQL, spelling/ranking,
  literal wildcard, authentication and response-contract checks. Hosted verification
  remains part of D13; no Neon data was changed by these tests.
- [x] Local Swagger HTTPS fix (2026-11-23): live read-only/invalid-body diagnostics
  confirmed an HTTP-generated OpenAPI server and a 403 for the HTTPS service
  Origin; empty requests without Origin correctly reached validation with 400.
  OpenAPI now declares relative `/api/v1`, and CORS additionally allows the exact
  host-supplied `RENDER_EXTERNAL_URL`. Eight targeted real-HTTP/CORS tests passed,
  including rejection of unrelated and lookalike origins. No registration email
  was sent by these diagnostics. Deployment and inbox acceptance remain D13/D07.
- [x] D05 (2026-11-23): Render logs show successful Neon connection using the
  TLS-required JDBC URL, validation of all 26 Flyway migrations and schema V26
  already up to date. Hosted `/api/v1/actuator/health` returns 200 with status UP.
- [x] D08 (2026-11-23): manual Docker Web Service deployed at
  `https://dravyasetu-backend.onrender.com`, using port 10000, context `/api/v1`
  and profiles `real-ai,real-knowledge,production`. The imported 22 settings
  matched the ignored `.env.render` file with existing generated secrets.
  HTTPS checks returned 200 for health, languages and Swagger HTML. Root `/`
  returns 404 because the backend has no root website; this is expected.
- [x] Repository cleanup (2026-11-23): removed empty frontend/Python scaffolds,
  redundant placeholders, obsolete status documentation, a completed one-off
  environment-copy helper, generated build/cache output and old startup logs.
  Kept requirements PDFs, all contracts, Java source/tests, V1–V26 migrations,
  private environment files, the database recovery dump and recovery tools.
  Root and teammate READMEs now link to canonical API/auth documentation; architecture
  notes are consolidated into `docs/architecture/integration-rules.md`. Corrected
  stale single-image AI documentation to match the agreed request contract.
  Validated 51 local documentation links, four sample response cases, shared JSON,
  both Compose configurations and Render build paths. No application logic changed.
- [x] Final local readiness audit (2026-11-23): reviewed the current backend scope
  and frontend handoff requirements in the PDFs against controllers and shared
  schemas. Fixed Swagger's camelCase schema mismatch by upgrading springdoc to
  the Spring Boot 4-compatible 3.2.1 and migrating two remaining Jackson imports.
  Request-ID filtering now precedes security, so 401 errors satisfy the error
  contract. Framework routing/method/binding errors retain their HTTP statuses;
  browser clients can read X-Request-Id and Retry-After. Logout now wraps token
  revocation and expired-token cleanup in one transaction, fixing an intermittent
  500 when expired revocations exist.
  Final package passed 177 tests, zero failures/errors/skips, including five real
  HTTP regression tests. An isolated PostgreSQL and local email capture service
  passed 45 HTTP checks covering auth/reset/logout, all 34 plant identities,
  multi-image identification/idempotency, chat/history, ownership, validation,
  CORS and HTTP errors. AI/Knowledge success paths used mocks and B2 was disabled
  in those smoke checks; this does not close D10 or D12. Browser Swagger checks
  verified health/languages 200, protected plants 401 with a nonempty request ID,
  and corrected snake_case plant fields. No additional external email was sent
  and no Neon application data was changed by the write tests. No CodeRabbit
  remote review was run because CLI availability could not be established.
- [x] D03 (2026-11-23) Neon direct endpoint authenticated over client TLS; destination
  public schema was verified empty. Actual destination PostgreSQL is 18.7, newer
  than source PostgreSQL 16.16. Singapore region selected in `render.yaml`.
- [x] D04 (2026-11-23) Source V25 preflight passed with no other source clients.
  Backed up to ignored `backups/local-before-neon-20261123T132118Z-bab7d9a7.dump`.
  Restored atomically with no owners/ACLs; every table count and sequence state
  matched. Preserved 7 users, 34 plants and all other data. Source data was not deleted.
- [x] Local Neon activation (2026-11-23): packaged backend started with real AI,
  real Knowledge and production profiles, applied V26 and returned health UP and
  the languages response. Both local `.env` files now use Neon and Brevo. Previous
  local connection settings are preserved in ignored `.env.local` and
  `backend/.env.local`, all private files mode 0600. The temporary startup test
  has stopped; no Render service has been created by this work.
- [x] Brevo account check (2026-11-23): API key authenticated; supplied sender is
  active. The one authorized deployment test was accepted (HTTP 201), and the user
  confirmed inbox arrival. The free sender domain is not DKIM-authenticated.
- [x] D01 (2026-11-23) Generated independent 48-byte random JWT/OTP secrets into both
  ignored environment files. Verified 96-character hex values, independence,
  cross-file equality and file mode 0600 without displaying values. Existing JWTs
  and OTPs issued under the old secrets become invalid after restart.
- [x] D02 (2026-11-23) Both Compose configurations, local environment files and the
  Render Blueprint enable real AI/Knowledge profiles. A profile-selection test
  proves mocks are absent even when the configured real URLs are unavailable.
  Live responses remain separately tracked in D12.
- [x] D06 (2026-11-23) Implemented Brevo HTTPS sender while retaining SMTP. Tests
  verify request shape, credential/provider failures and exactly one sender per
  provider selection. Inbox verification remains D07. Suite plus the added profile
  test: 172 passing tests, zero failures/errors. Compose and Blueprint structure
  checks pass; Render has not been deployed by this work.
- Database/application changes through V26 passed 168 tests before deployment work,
  including real PostgreSQL, concurrency and migration-upgrade tests. This does not
  establish hosted deployment readiness or live service availability.

## Inputs still needed

- React dev port(s) and eventual web-app origin.
- Render URL is `https://dravyasetu-backend.onrender.com`; Neon and Brevo settings
  were entered in its Environment form. Hosted email flows remain D07; don't
  paste secret values into tracked files or documentation.
- Confirmation of existing B2 bucket/key settings and eventual browser origins.

Detailed setup steps: `docs/DEPLOYMENT_SETUP.md`.

## Local DNS and database recovery notes

This machine's resolver fails for the valid Neon hostname; Google and Cloudflare
DNS-over-HTTPS both resolve it. Migration tools used a per-process address with
the original hostname retained for TLS SNI. `scripts/neon-verify.py` uses a temporary
JVM hosts file only on this machine. No IP address is pinned in `DB_URL`, and no
system DNS settings were changed. Render must use its normal DNS resolution.

For local verification, build the backend package and run
`python3 scripts/neon-verify.py`; add `--serve` to keep the backend on localhost:18088.
It never sends email automatically.

Original database volume: `dravyasetu_postgres_data`. Original container's port
5432 was occupied by another service; a migration container named
`dravyasetu-migration-source` exposed the same existing data on localhost:15432.
That temporary container is now stopped; its container and data volume remain
available for recovery. `docker start dravyasetu-migration-source` restarts the
original local copy on that port without touching Neon.
Do not delete the volume or backups. Do not run `neon-migrate.py restore` after
cutover: it deliberately refuses matching source/target settings or nonempty targets.
