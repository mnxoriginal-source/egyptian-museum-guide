# Egyptian Museum Smart Guide · دليل المتحف المصري الذكي

Bilingual (Arabic / English) museum guide: a **Flutter** app with its own **ASP.NET Core API + SQL Server**.
Visitors enter with a one-time code from staff; staff manage codes and content from the app's admin area.

| | |
|---|---|
| **Start here (Arabic)** | [`START_HERE.md`](START_HERE.md) |
| How to run (English, Visual Studio) | [`HOW_TO_RUN.md`](HOW_TO_RUN.md) |
| API reference | [`API_DOCUMENTATION.md`](API_DOCUMENTATION.md) |
| Database diagram | [`docs/ERD.md`](docs/ERD.md) |
| Status / tests | [`IMPLEMENTATION_REPORT.md`](IMPLEMENTATION_REPORT.md) · [`TESTING_REPORT.md`](TESTING_REPORT.md) |

```
Backend/            ASP.NET Core 11 API (MuseumGuide_API.slnx) + xUnit tests
Mobile/museum_guide Flutter app (Android, iOS, web)
run/                setup-once.ps1, start.ps1
1-setup-once.cmd    one-time setup on a new PC
2-start.cmd         start API + emulator + app
```
