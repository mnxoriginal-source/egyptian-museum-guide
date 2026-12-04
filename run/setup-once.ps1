# One-time setup for the Egyptian Museum Guide on a new PC. See START_HERE.md
#
#   .\run\setup-once.ps1                       # asks for the admin email/password
#   .\run\setup-once.ps1 -AdminEmail a@b.c -AdminPassword 'Xyz12345'   # non-interactive
#   .\run\setup-once.ps1 -Auto                 # no questions: admin@museum.local with a generated password,
#                                              # written to run\local-admin.txt (used by 0-START-HERE.cmd)
#
# What it does:
#   1. Checks .NET 11 SDK and SQL Server (Flutter is optional: only needed to rebuild the app).
#   2. Stores secrets with `dotnet user-secrets` (outside the project folder):
#      JWT signing key, IP fingerprint salt, first admin account, optional AI key.
#   3. Creates the SQL Server database (EF Core migrations) and seeds the catalog.
#   4. Prepares the Flutter app (packages + env/dev.json for the Android emulator).
param(
    [string]$AdminEmail,
    [string]$AdminPassword,
    [string]$AnthropicApiKey,
    [string]$SqlServer = 'localhost',
    [switch]$Auto
)

# Native tools (dotnet, flutter) write progress to stderr; failures are checked via $LASTEXITCODE.
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$api = Join-Path $root 'Backend\MuseumGuide_API'
$mobile = Join-Path $root 'Mobile\museum_guide'

function Step($text) { Write-Host "`n== $text" -ForegroundColor Yellow }
function Ok($text) { Write-Host "   OK  $text" -ForegroundColor Green }
function Fail($text) { Write-Host "   !!  $text" -ForegroundColor Red; exit 1 }
function RandomSecret([int]$bytes = 48) {
    $b = New-Object byte[] $bytes
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($b) } finally { $rng.Dispose() }
    return [Convert]::ToBase64String($b)
}

Step 'Checking tools'
if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { Fail '.NET SDK not found. Install .NET 11 SDK from https://dotnet.microsoft.com/download' }
if (-not ((dotnet --list-sdks) -match '^11\.')) { Fail '.NET 11 SDK not found (dotnet --list-sdks). Install it, then run this again.' }
Ok ".NET $((dotnet --list-sdks | Select-String '^11\.' | Select-Object -First 1).ToString().Split(' ')[0])"
$hasFlutter = [bool](Get-Command flutter -ErrorAction SilentlyContinue)
if ($hasFlutter) { Ok 'Flutter' } else { Write-Host '   --  Flutter not found: skipped. Not needed for the ready APK; install it only to rebuild the app or use the emulator.' -ForegroundColor DarkYellow }
$sqlServices = Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -like 'MSSQL*' -and $_.Status -eq 'Running' }
if (-not $sqlServices) { Fail 'No running SQL Server found. Install SQL Server Developer/Express and start it.' }
Ok "SQL Server ($($sqlServices.Name -join ', '))"

Step 'Storing secrets (dotnet user-secrets, not in the project folder)'
Push-Location $api
try {
    $existing = (dotnet user-secrets list 2>$null) -join "`n"
    if ($existing -notmatch 'Jwt:SigningKey') { dotnet user-secrets set 'Jwt:SigningKey' (RandomSecret 48) | Out-Null; Ok 'JWT signing key generated' } else { Ok 'JWT signing key already set' }
    if ($existing -notmatch 'App:FingerprintSalt') { dotnet user-secrets set 'App:FingerprintSalt' (RandomSecret 24) | Out-Null; Ok 'Fingerprint salt generated' }
    if ($SqlServer -ne 'localhost') {
        dotnet user-secrets set 'ConnectionStrings:DefaultConnection' "Data Source=$SqlServer;Database=MuseumGuide;Integrated Security=True;Encrypt=True;Trust Server Certificate=True" | Out-Null
        Ok "Database server: $SqlServer"
    }

    if ($existing -notmatch 'Bootstrap:AdminEmail') {
        $generated = $false
        if ($Auto) {
            if (-not $AdminEmail) { $AdminEmail = 'admin@museum.local' }
            if (-not $AdminPassword) {
                # Letters and digits only, with guaranteed upper, lower and digit.
                $AdminPassword = 'Mu' + ((RandomSecret 24) -replace '[^A-Za-z0-9]', '').Substring(0, 12) + '7k'
                $generated = $true
            }
        }
        if (-not $AdminEmail) { $AdminEmail = Read-Host 'Admin email (for the app''s staff sign-in)' }
        if (-not $AdminPassword) {
            $secure = Read-Host 'Admin password (8+ chars, upper, lower, digit)' -AsSecureString
            $AdminPassword = [System.Net.NetworkCredential]::new('', $secure).Password
        }
        if ($AdminPassword.Length -lt 8 -or $AdminPassword -cnotmatch '[A-Z]' -or $AdminPassword -cnotmatch '[a-z]' -or $AdminPassword -notmatch '\d') {
            Fail 'The password needs 8+ characters with an uppercase letter, a lowercase letter and a digit.'
        }
        dotnet user-secrets set 'Bootstrap:AdminEmail' $AdminEmail | Out-Null
        dotnet user-secrets set 'Bootstrap:AdminPassword' $AdminPassword | Out-Null
        Ok "First admin: $AdminEmail (created when the API first starts)"
        if ($generated) {
            # Git-ignored; stays on this PC. The password is also in user-secrets (dotnet user-secrets list).
            @(
                'Local admin for the Egyptian Museum Guide (this PC only).',
                'Created by run\setup-once.ps1. This file is git-ignored; do not share it.',
                '',
                "Email:    $AdminEmail",
                "Password: $AdminPassword",
                '',
                'Sign in from the app: access screen -> "Museum staff sign in".',
                'To change it: sign in, then Admin -> Staff roles.'
            ) | Out-File -Encoding utf8 (Join-Path $root 'run\local-admin.txt')
            Ok 'Admin email and password saved to run\local-admin.txt'
        }
    } else { Ok 'Admin account already configured' }

    if ($existing -notmatch 'AI:AnthropicApiKey') {
        if (-not $Auto -and -not $PSBoundParameters.ContainsKey('AnthropicApiKey') -and [Environment]::UserInteractive) {
            $AnthropicApiKey = Read-Host 'Anthropic API key for the AI companion (optional, press Enter to skip)'
        }
        if ($AnthropicApiKey) { dotnet user-secrets set 'AI:AnthropicApiKey' $AnthropicApiKey | Out-Null; Ok 'AI companion key stored' } else { Ok 'AI companion skipped (it will say "not enabled")' }
    }
} finally { Pop-Location }

Step 'Creating the database (EF Core migrations)'
Push-Location (Join-Path $root 'Backend')
try {
    dotnet tool restore | Out-Null
    dotnet ef database update --project MuseumGuide_API 2>&1 | ForEach-Object { "   $_" }
    if ($LASTEXITCODE -ne 0) { Fail 'Database migration failed (see above).' }
    Ok 'Database MuseumGuide is up to date'
} finally { Pop-Location }

if (-not $hasFlutter) {
    if (-not $Auto) { Write-Host "`nSetup complete. Next: .\3-start-for-phone.cmd (the ready app is Release\MuseumGuide.apk)" -ForegroundColor Cyan }
    return
}

Step 'Preparing the Flutter app'
Push-Location $mobile
try {
    flutter pub get | Out-Null
    if ($LASTEXITCODE -ne 0) { Fail 'flutter pub get failed.' }
    New-Item -ItemType Directory -Force env | Out-Null
    if (-not (Test-Path env\dev.json)) {
        # 10.0.2.2 is this PC as seen from the Android emulator.
        [ordered]@{ API_BASE_URL = 'http://10.0.2.2:5080'; APP_ENV = 'development'; DEV_PREVIEW_ACCESS = 'false'; PUBLIC_GUIDE_BASE_URL = '' } |
            ConvertTo-Json | Out-File -Encoding utf8 env\dev.json
    }
    Ok 'Packages installed, env\dev.json ready'
} finally { Pop-Location }

if (-not $Auto) { Write-Host "`nSetup complete. Next: .\2-start.cmd  (or .\run\start.ps1)" -ForegroundColor Cyan }
