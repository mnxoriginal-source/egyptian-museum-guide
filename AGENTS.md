# Agent notes

The project is a Flutter app (`Mobile/museum_guide`) and its ASP.NET Core 11 API with SQL Server (`Backend/`).

## Museum Guide rules
- Every user-facing string goes in `Mobile/museum_guide/lib/app/localization/app_strings.dart` with both English and Arabic; Arabic is the default and lays out right-to-left.
- Visitor access is decided only by the API: codes are stored as SHA-256 hashes, redeemed atomically into expiring visit sessions, and the opaque session token is validated server-side (`X-Museum-Session`) on every visitor call. Never treat a client-side flag as proof of access.
- Privileged actions are enforced by the API's `Staff` / `Admin` policies, never only hidden in the UI. Signing keys, admin bootstrap credentials, the AI key and payment secrets live in user-secrets or environment variables, never in the repository or the app.
- The API speaks snake_case JSON and returns errors as `{"error": "<code>"}`; add new codes to `AppFailure.fromServer` and `AppStrings.failure`.
- The bundled catalog is an offline fallback merged with API artifacts: API text wins, API-only artifacts are kept.
- Never invent historical facts, museum locations, floor plans, walking distances or 3D models. Unverified or illustrative content must be labelled as such.
- Schema changes: edit the entities/configurations, then `dotnet ef migrations add <Name> --project MuseumGuide_API -o Data/Migrations` from `Backend/`. Never edit an applied migration.
- Before calling a change done: `dotnet test Backend/MuseumGuide_API.slnx`, and `flutter analyze` + `flutter test` in `Mobile/museum_guide`.
