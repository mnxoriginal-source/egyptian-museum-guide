# Museum Guide — Flutter app

Part of the Egyptian Museum Smart Guide. Setup and run instructions are at the repository root:
[`START_HERE.md`](../../START_HERE.md) (Arabic) and [`HOW_TO_RUN.md`](../../HOW_TO_RUN.md).

```powershell
flutter pub get
flutter run --dart-define-from-file=env/dev.json     # env/dev.json: {"API_BASE_URL": "http://10.0.2.2:5080"}
flutter analyze
flutter test
```

- `API_BASE_URL` must be HTTPS, except local addresses (`localhost`, `127.0.0.1`, `10.0.2.2`) in development.
- `--dart-define=DEV_PREVIEW_ACCESS=true` (debug builds only) opens a labelled preview without a visit code.

Structure: `lib/app` (router, theme, strings, providers), `lib/core` (config, `ApiClient`, errors, storage,
widgets), `lib/shared` (models, bundled catalog), `lib/features/*` (one folder per feature).
