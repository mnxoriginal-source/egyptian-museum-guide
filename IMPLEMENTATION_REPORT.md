# Implementation report — Egyptian Museum Smart Guide

Status as of 2026-12-04. The project is self-contained: a Flutter app (`Mobile/museum_guide`) and its own
ASP.NET Core 11 API with SQL Server (`Backend/`). No third-party backend or hosted service is required.

"Done" = implemented and covered by passing tests and/or verified running on the Android emulator.

## Feature status

| Feature | Status | Where |
|---|---|---|
| Visit-code entry screen (public start, Arabic RTL default) | **Done**, verified on emulator | `Mobile/.../features/access/` |
| Hashed codes, atomic single-use redemption, expiry, revocation, rate limit, audit log | **Done** (tested incl. 8 concurrent redemptions) | `Backend/.../Services/AccessService.cs` |
| Opaque visit token in secure storage, server-validated on every visitor call, re-checked on resume / every 5 min | **Done** | `VisitSessionAuthHandler`, `access_controller.dart` |
| Staff sign-in (Identity + JWT, lockout, role-change invalidates token) | **Done** | `AuthServices.cs`, `staff_controller.dart` |
| Staff: generate/revoke codes, code status, activity, statistics | **Done** | `StaffController`, `admin_screens.dart` |
| Catalog (5 original artifacts, 4 collections, bilingual, verification status, illustrative labels) | **Done** | `CatalogSeed`, `bundled_catalog.dart` |
| Home, collections, Arabic-aware search, artifact detail | **Done** | `features/home`, `search`, `artifacts` |
| Favorites / progress / journeys synced per visit, offline queue | **Done** | `VisitorDataService`, `favorites_repository.dart` |
| Offline catalog (cache → bundled fallback) | **Done** | `catalog_repository.dart` |
| Indoor map: floors, halls, verified-only routing, step-free, distance only when measured | **Done (logic)**, no official plan data exists | `route_planner.dart`, admin map screens |
| QR scanner + server resolution of artifact/hall/label codes | **Done (logic)**; camera not device-tested | `features/scanner`, `/api/qr/resolve` |
| Audio guide: ar/en, play/pause/resume/stop, speed, transcript, TTS fallback, offline download | **Done (logic)**; Android has no lock-screen media controls | `features/audio_guide` |
| 3D/AR viewer (real GLB only, honest "no scan" state) | **Built**; no models uploaded yet | `features/ar_viewer` |
| AI companion (Claude via official Anthropic SDK, catalog-grounded, rate-limited, refusal fallback) | **Built, needs `AI:AnthropicApiKey`**; tested with a fake model | `CompanionService.cs` |
| Donations: sandbox (always pending) and Paymob with HMAC-verified callback | **Sandbox done**; live needs Paymob keys | `DonationService.cs` |
| Admin content: artifacts, uploads (magic-byte checked), transcripts, categories, floors/halls/paths, announcements, staff accounts | **Done** (API tested; UI analyzed) | `ContentAdminController`, admin screens |
| Accessibility: text size 85–160 %, high contrast, reduced motion, semantics | **Done** (tested at max size) | `settings`, theme |
| Light/dark/high-contrast themes, Egyptian design system | **Done** | `app/theme` |

## Architecture

- **Backend:** Controllers → Services → EF Core (`AppDbContext`, configurations, one migration). Identity for
  staff; custom authentication handler for visitor sessions; policies `Visitor`, `Staff`, `Admin`; fallback
  policy requires authentication; ASP.NET rate limiter; ProblemDetails-free `{error}` envelope; Swagger.
- **Mobile:** feature-first, Riverpod 3, GoRouter 18 with an access guard, repository pattern over a single
  `ApiClient`, `AppStrings` with every string in both languages.

## Remaining external dependencies

1. **Anthropic API key** for the AI companion (optional).
2. **Paymob merchant account** for live donations; verify the HMAC field order against Paymob's current docs.
3. **Museum content:** verified records, photographs, narration, GLB scans, an official floor plan, QR labels.
4. **Physical-device testing** of the camera, background audio and AR.
5. **Production hosting** with HTTPS for the API and release signing for Android/iOS.
6. Optional: Android media notification (`just_audio_background`), a floor-plan image editor in the admin area.
