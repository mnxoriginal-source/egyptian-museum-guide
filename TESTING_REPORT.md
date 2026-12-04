# Testing report

Environment: Windows 11, .NET 11.0.100, SQL Server (local default instance), Flutter 3.44.6. Date: 2026-12-04.

## Results

| Check | Result |
|---|---|
| `dotnet build` (API) | Succeeded, 0 warnings |
| `dotnet test Backend/MuseumGuide_API.slnx` | **56 / 56 passed** against a throwaway SQL Server database |
| `flutter analyze` | No issues |
| `flutter test` | **75 / 75 passed** |
| `run\setup-once.ps1` on this PC | Succeeded: secrets stored, database `MuseumGuide` migrated, app prepared |
| Live API smoke test | Health, catalog (4 categories / 5 artifacts), admin login, code generation, redemption, reuse refused (`used`), stats |
| Android emulator (API 36) | App built and ran; real code redeemed through the API; home screen rendered in Arabic RTL; the API logged `redeem_authorized` |

## Backend tests (`Backend/MuseumGuide_API.Tests`)
- **Access:** single-use redemption; only hashes stored; 8 concurrent redemptions → exactly 1 succeeds;
  malformed / never-issued / expired codes; revoking a code ends its visit immediately; ending a visit
  invalidates the token; visitor endpoints require a session (`session_missing` / `session_invalid`);
  access log stores salted fingerprints, never IPs; redeem rate limit (`429 rate_limited`).
- **Catalog:** public, seeded with the original bilingual content and verification status; map starts empty.
- **Visitors:** favorites/progress round-trip and isolation between visits; journeys owned per visit;
  QR resolution and rejection of hostile payloads; sandbox donations never confirmed; companion grounding
  and "not configured" response; draft vs published announcements.
- **Admin:** login required; wrong password → lockout after 5; staff can issue codes but not edit content;
  revoking a role kills the existing token; artifact create/validate/locate/transcript/delete; duplicate
  QR label rejected; uploads checked by magic bytes and served back; invalid map paths rejected.
- **Units:** code alphabet/uniqueness/normalisation, SHA-256 vector, session tokens, QR parser,
  Paymob HMAC message and constant-time signature check, upload signatures.

## Mobile tests (`Mobile/museum_guide/test`)
- API client: visit token vs staff token headers, admin paths, multipart uploads, absolute media URLs,
  typed failures (`session_revoked`, `account_locked`).
- Access repository and route guard (statuses, offline grace, dev preview disabled, open-redirect protection).
- Catalog merge, Arabic-normalised search, QR parsing, verified-only routing, journey planner, achievements.
- Favorites offline queue and conflict rule, catalog cache, donations sandbox.
- Widgets: Arabic RTL / English LTR, code formatter, redeem flow, revoked session, artifact labels,
  TTS fallback, tablet layout, 160 % text + high contrast without overflow, admin guard.

## Bugs found and fixed while testing
- Hall coordinates were serialised as `xm`/`ym` instead of `x_m`/`y_m`, so coordinates from the app were dropped.
- Windows PowerShell 5.1 incompatibilities in the setup script (`??`, `RandomNumberGenerator.Fill`, stderr handling).
- Earlier: card/badge overflow at large text sizes; serif digits in the visit-code field.

## Not verified
- Camera QR scanning, background audio and AR on a physical device.
- A real Claude call (no API key configured) and a live Paymob payment.

## Release APK over Wi-Fi (2026-12-04)
- `flutter build apk --release` with `API_BASE_URL=http://192.168.100.122:5080` → `Release/MuseumGuide.apk` (76 MB).
- API started with the `http-lan` profile (listening on `0.0.0.0:5080`).
- The APK was installed fresh on the emulator. A new code was redeemed through the PC's network address; the API logged
  `redeem_authorized`; admin sign-in opened the dashboard with live statistics; a code was generated from inside the app.
- Not covered: Windows Firewall from a separate physical phone (the rule is added by `3-start-for-phone.cmd` with the
  user's administrator approval).
- Flutter tests now 75 / 75 (added server-address rules and persistence); backend 56 / 56.
