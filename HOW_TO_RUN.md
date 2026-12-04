# How to run — Egyptian Museum Smart Guide

Arabic step-by-step guide: [`START_HERE.md`](START_HERE.md).

## Requirements
- .NET 11 SDK (or Visual Studio 2026), SQL Server (Developer/Express) running locally
- Flutter stable, Android Studio with an emulator

## One click (any Windows PC)
`0-START-HERE.cmd`: installs a missing .NET 11 SDK / SQL Server Express with winget (after asking), runs the setup
without questions the first time (admin `admin@museum.local`, generated password saved to the git-ignored
`run/local-admin.txt`), then starts the API for phones on the same Wi-Fi and prints the address. Flutter is not needed
for this; the phone uses `Release/MuseumGuide.apk`. Arabic summary: `README-AR.txt`.

## App icon
Source art in `Mobile/museum_guide/assets/launcher`, drawn by `tool/make_icon_svgs.js` from the in-app `MuseumEmblem`.
After changing it: render the SVGs to 1024 px PNGs, then `dart run flutter_launcher_icons`.

## Quick start
```powershell
.\1-setup-once.cmd     # once per PC: secrets, database, Flutter packages, env/dev.json
.\2-start.cmd          # API (http://localhost:5080, Swagger at /swagger) + emulator + app
```

## From Visual Studio
1. Run `1-setup-once.cmd` once (it stores the JWT key and first admin in user-secrets and migrates the database).
2. Open `Backend/MuseumGuide_API.slnx`, choose the **http** profile, press F5. Swagger opens.
3. Run the app: `cd Mobile\museum_guide` then `flutter run --dart-define-from-file=env/dev.json`.
4. Tests: Test Explorer → Run All (needs the local SQL Server; each test run uses a throwaway database).

## Manual commands
```powershell
cd Backend
dotnet tool restore
dotnet user-secrets --project MuseumGuide_API set "Jwt:SigningKey" "<64 random characters>"
dotnet user-secrets --project MuseumGuide_API set "Bootstrap:AdminEmail" "you@example.org"
dotnet user-secrets --project MuseumGuide_API set "Bootstrap:AdminPassword" "<8+ chars, Aa1>"
dotnet ef database update --project MuseumGuide_API
dotnet run --project MuseumGuide_API --launch-profile http
dotnet test MuseumGuide_API.slnx

cd ..\Mobile\museum_guide
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5080
flutter test
```

## Configuration
| Setting | Where | Notes |
|---|---|---|
| `ConnectionStrings:DefaultConnection` | appsettings.json / user-secrets | default `localhost`, database `MuseumGuide`, Windows auth |
| `Jwt:SigningKey` | user-secrets / env `Jwt__SigningKey` | required, 32+ chars; the API refuses to start without it |
| `Bootstrap:AdminEmail` / `AdminPassword` | user-secrets | creates the first admin when none exists |
| `AI:AnthropicApiKey`, `AI:Model` | user-secrets | optional; default model `claude-opus-5-5` |
| `Paymob:*` | user-secrets / env | optional; without it donations are sandbox (always pending) |
| `API_BASE_URL` | `Mobile/museum_guide/env/dev.json` | `http://10.0.2.2:5080` for the emulator; HTTPS required for non-local hosts |

## Production
- Host the API on IIS/Azure App Service/Linux with HTTPS; set secrets as environment variables (`Jwt__SigningKey`, …);
  see `Backend/appsettings.Production.example.json`. Run `dotnet ef database update` (or a migration bundle) on deploy.
- Back up the `MuseumGuide` database and `App_Data/uploads`.
- Build the app with an `env/prod.json` pointing at the HTTPS API:
  `flutter build appbundle --release --dart-define-from-file=env/prod.json` (Android) /
  `flutter build ipa --release --dart-define-from-file=env/prod.json` (iOS, on macOS).
- Configure Android release signing and the iOS team/bundle id before publishing.

## On a phone over Wi-Fi
1. `3-start-for-phone.cmd`: starts the API on all interfaces (`http-lan` profile), adds a Windows Firewall rule for port 5080
   limited to the local subnet (asks for administrator approval once), and prints the PC's address.
2. Install `Release/MuseumGuide.apk` on the phone (allow installing from this source / Play Protect "install anyway").
3. In the app: welcome screen → **Server address** → `192.168.x.x:5080` → Test connection → Save.
   The app accepts plain HTTP only for this device and private network addresses; anything else must be HTTPS.
