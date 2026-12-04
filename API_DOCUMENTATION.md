# API documentation — MuseumGuide_API

Base URL (development): `http://localhost:5080` (emulator: `http://10.0.2.2:5080`). Interactive docs: `/swagger`.

- JSON uses **snake_case** (`name_en`, `session_token`). Enums are snake_case strings (`verified`, `pending`).
- Errors: `{"error": "<code>"}` with an HTTP status, e.g. `401 {"error":"session_revoked"}`, `400 {"error":"invalid_parameters"}`, `429 {"error":"rate_limited"}`.

## Authentication

| Who | How | Header |
|---|---|---|
| Visitor | Redeem a visit code → opaque `session_token` (256-bit, only its SHA-256 is stored) | `X-Museum-Session: <session_token>` |
| Staff / admin | `POST /api/auth/login` → JWT (12 h). Revoking a role or deactivating the user ends the token immediately | `Authorization: Bearer <jwt>` |

Roles: `Admin` (everything), `Staff` (codes, activity, stats, donations, announcements). The app calls Staff "moderator".

## Public

| Method | Path | Description |
|---|---|---|
| GET | `/health` | Database reachability |
| GET | `/api/catalog` | `{categories[], artifacts[]}`: each artifact has bilingual text, `verification_status`, `image_url`, `model_url`, `hall_id`, `location_verified`, `audio_guides[]` |
| GET | `/api/map` | `{floors[], halls[], connections[]}` (empty until staff import an official plan) |
| GET | `/api/notifications` | Published, unexpired announcements |
| GET | `/uploads/{file}` | Uploaded images, narration, GLB models |

## Visitor access

| Method | Path | Body / header | Responses |
|---|---|---|---|
| POST | `/api/access/redeem` | `{"code":"ABCDE-FGHJK"}` | `200 {status:"authorized", session_token, session_id, expires_at}` · `400 {status:"invalid"}` · `409 {status:"used"\|"expired"\|"revoked"}` · `429 {status:"rate_limited"}` (10 / 10 min per IP) |
| GET | `/api/access/session` | `X-Museum-Session` | `200 {status:"active", expires_at}` · `401 {status:"expired"\|"revoked"\|"invalid"}` |
| POST | `/api/access/end` | `X-Museum-Session` | Ends the visit |

Redemption is a single atomic `UPDATE … WHERE UsedAt IS NULL AND RevokedAt IS NULL AND ExpiresAt > now`, so a code opens exactly one visit even under concurrent attempts.

## Visitor (needs `X-Museum-Session`)

| Method | Path | Description |
|---|---|---|
| GET | `/api/me/favorites` | `{artifact_ids[]}` |
| PUT / DELETE | `/api/me/favorites/{artifactId}` | Add / remove (idempotent) |
| GET | `/api/me/progress` | Visited artifacts |
| PUT | `/api/me/progress/{artifactId}` | Mark visited |
| PUT | `/api/me/journeys/{id}` | Save a journey `{id, title, duration_minutes (10–480), artifact_ids[], interests[], completed_artifact_ids[], started_at, completed_at}` |
| POST | `/api/qr/resolve` | `{payload}`: accepts `emsg://artifact/<id>`, `emsg://hall/<id>`, `https://…/artifacts/<id>`, `EMSG:<label>`; `422` for anything else |
| POST | `/api/companion/ask` | `{message, locale:"ar"\|"en", artifact_id?, history[]}` → `{answer, artifact_ids[]}`. Grounded on the catalog only; `503 ai_not_configured` without a key; 20 requests / 10 min per visit |
| POST | `/api/donations` | `{amount_egp (1–1,000,000), purpose: heritage_preservation\|education\|conservation}` → `{mode:"sandbox"\|"live", donation, checkout_url}` |
| GET | `/api/donations` · `/api/donations/{id}` | History / status (own donations only) |

## Staff (JWT, role Admin or Staff)

| Method | Path | Description |
|---|---|---|
| POST | `/api/auth/login` | `{email, password}` → `{access_token, expires_at, user{email, roles}}`. Lockout after 5 wrong passwords (15 min) |
| GET | `/api/auth/me` | Current staff user |
| GET | `/api/admin/stats` | `artifacts, active_sessions, unused_codes, redemptions_24h, failed_attempts_24h, donations_pending, donations_confirmed` |
| POST | `/api/admin/codes` | `{count (1–200), valid_hours (1–720), session_minutes (15–1440), label}` → plaintext codes, **shown once** |
| GET | `/api/admin/codes` | Status per code: `unused`, `used`, `expired`, `revoked`, plus its sessions |
| POST | `/api/admin/codes/{id}/revoke` | Revokes the code and ends any visit it opened |
| POST | `/api/admin/sessions/{id}/revoke` | Ends one visit |
| GET | `/api/admin/activity` | Entry attempts and code actions (IP stored only as a salted hash) |
| GET | `/api/admin/donations` | All donation records |
| GET · POST · PUT · DELETE | `/api/admin/notifications[/{id}]` | Announcements (`kind`: announcement, exhibition, closure, event) |

## Admin only (JWT, role Admin)

| Method | Path | Description |
|---|---|---|
| PUT / DELETE | `/api/admin/artifacts/{id}` | Create/update (bilingual text, category, `verification_status`, `qr_code`, `featured`, `sort_order`, https `source_url`) / delete |
| PUT | `/api/admin/artifacts/{id}/location` | `{hall_id, verified}` |
| PUT | `/api/admin/artifacts/{id}/transcripts/{ar\|en}` | `{transcript}` |
| POST | `/api/admin/artifacts/{id}/files/{image\|audio_ar\|audio_en\|model}` | multipart `file`; checked by extension **and** magic bytes; images ≤ 10 MB, audio/models ≤ 50 MB |
| PUT | `/api/admin/categories/{id}` | Names and descriptions |
| PUT / DELETE | `/api/admin/floors/{id}`, `/api/admin/halls/{id}` | Halls take `x_m, y_m, width_m, height_m` (metres) |
| PUT | `/api/admin/connections` | `{from_hall_id, to_hall_id, distance_m, connection_type, wheelchair_accessible, bidirectional, verified}` |
| DELETE | `/api/admin/connections/{from}/{to}` | |
| GET | `/api/admin/staff` | Staff accounts and roles |
| POST | `/api/admin/staff` | `{email, password, full_name, role: "admin"\|"moderator"}`: creates the account or grants the role |
| DELETE | `/api/admin/staff/{userId}/roles/{role}` | Revokes a role (not your own admin role) |

## Payment webhook

| Method | Path | Description |
|---|---|---|
| POST | `/api/donations/paymob/callback?hmac=…` | Paymob transaction callback, verified with HMAC-SHA512 (constant-time). The only path that can confirm a donation. `404` while Paymob is not configured |
