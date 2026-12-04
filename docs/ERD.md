# Database (SQL Server, EF Core) — MuseumGuide

Created by the migration in `Backend/MuseumGuide_API/Data/Migrations`. Staff accounts use the standard
ASP.NET Identity tables (`AspNetUsers`, `AspNetRoles`, `AspNetUserRoles`, …). Visitors have no account:
their data belongs to a `VisitSession`.

```mermaid
erDiagram
    Categories ||--o{ Artifacts : contains
    Floors ||--o{ Halls : has
    Halls ||--o{ Artifacts : "located in (optional)"
    Halls ||--o{ HallConnections : "from / to"
    Artifacts ||--o{ AudioGuides : "ar / en narration"
    AccessCodes ||--o{ VisitSessions : opens
    VisitSessions ||--o{ Favorites : owns
    VisitSessions ||--o{ VisitedArtifacts : owns
    VisitSessions ||--o{ Journeys : owns
    VisitSessions |o--o{ Donations : makes
    Artifacts ||--o{ Favorites : ""
    Artifacts ||--o{ VisitedArtifacts : ""
    AspNetUsers ||--o{ AspNetUserRoles : "Admin / Staff"

    Categories { string Id PK "pharaohs, gods, treasures, tombs" }
    Artifacts {
        string Id PK "lowercase-with-dashes"
        string CategoryId FK
        string VerificationStatus "Verified | Unverified | Illustrative"
        string QrCode UK "nullable"
        string HallId FK "nullable"
        bool LocationVerified
        string ImageUrl
        string ModelUrl "null = no real 3D scan"
    }
    AudioGuides { guid Id PK  string ArtifactId FK  string Language "ar | en, unique per artifact" }
    Floors { string Id PK  double PlanWidthM  double PlanHeightM  bool Verified }
    Halls { string Id PK  string FloorId FK  double XM  double YM  double WidthM  double HeightM  string QrCode UK }
    HallConnections { guid Id PK  string FromHallId FK  string ToHallId FK  double DistanceM  bool Verified }
    AccessCodes { guid Id PK  string CodeHash UK "SHA-256 only"  datetime ExpiresAt  datetime UsedAt  datetime RevokedAt  int SessionMinutes "15-1440" }
    VisitSessions { guid Id PK  guid AccessCodeId FK  string TokenHash UK "SHA-256 only"  datetime ExpiresAt  datetime RevokedAt }
    AccessEvents { long Id PK  string Event  string ClientFingerprint "salted hash, never the IP" }
    Favorites { guid VisitSessionId PK  string ArtifactId PK }
    VisitedArtifacts { guid VisitSessionId PK  string ArtifactId PK }
    Journeys { guid Id PK  guid VisitSessionId FK  int DurationMinutes "10-480" }
    Donations { guid Id PK  guid VisitSessionId FK  int AmountEgp "1-1000000"  string PaymentStatus "Pending | Confirmed | Failed | Refunded"  bool IsSandbox }
    Notifications { guid Id PK  string Kind  datetime PublishedAt  datetime ExpiresAt }
```

Check constraints enforce: audio language `ar`/`en`, connection types and positive distances, no self-connections,
visit length 15–1440 minutes, journey length 10–480 minutes, donation amount and purpose, announcement kinds.
