# One click on any Windows PC (0-START-HERE.cmd). Safe to run every time.
#   1. Installs what is missing (.NET 11 SDK, SQL Server Express) with winget, after asking.
#   2. Runs the setup without questions the first time (admin password generated -> run\local-admin.txt).
#   3. Starts the API for phones on the same Wi-Fi and shows the address and the admin sign-in.
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot

function Step($text) { Write-Host "`n== $text" -ForegroundColor Yellow }
function Ok($text) { Write-Host "   OK  $text" -ForegroundColor Green }
function Stop-WithMessage($text) { Write-Host "`n   !!  $text" -ForegroundColor Red; exit 1 }
function Update-Path { $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') }
function Test-DotNet11 { [bool]((Get-Command dotnet -ErrorAction SilentlyContinue) -and ((dotnet --list-sdks 2>$null) -match '^11\.')) }
function Get-SqlServices { Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'MSSQLSERVER' -or $_.Name -like 'MSSQL$*' } }

function Install-WithWinget($id, $what) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Stop-WithMessage "$what is missing and winget is not available. Install it yourself, then run this again."
    }
    Write-Host "   Installing $what (this can take several minutes; Windows may ask for permission)..."
    winget install --id $id --exact --source winget --accept-package-agreements --accept-source-agreements
    Update-Path
}

# Files from a downloaded ZIP are marked "from the internet"; clear that for our own scripts.
@(Get-ChildItem (Join-Path $root '*.cmd')) + @(Get-ChildItem (Join-Path $PSScriptRoot '*.ps1')) | Unblock-File -ErrorAction SilentlyContinue

Step 'Checking what this PC needs'
$missing = @()
if (-not (Test-DotNet11)) { $missing += '.NET 11 SDK' }
if (-not (Get-SqlServices)) { $missing += 'SQL Server Express' }
if ($missing) {
    Write-Host "   Missing: $($missing -join ', ')"
    $answer = Read-Host '   Install them now from Microsoft (winget)? [Y/n]'
    if ($answer -match '^(n|no|la)$') { Stop-WithMessage "Install $($missing -join ' and ') yourself, then run this again. See START_HERE.md." }
    if ($missing -contains '.NET 11 SDK') { Install-WithWinget 'Microsoft.DotNet.SDK.11' '.NET 11 SDK' }
    if ($missing -contains 'SQL Server Express') { Install-WithWinget 'Microsoft.SQLServer.2025.Express' 'SQL Server Express' }
}
if (-not (Test-DotNet11)) { Stop-WithMessage '.NET 11 SDK is still not found. Close this window and run 0-START-HERE.cmd again (a new window sees newly installed programs).' }
Ok '.NET 11 SDK'

$sql = Get-SqlServices | Sort-Object { if ($_.Name -eq 'MSSQLSERVER') { 0 } else { 1 } } | Select-Object -First 1
if (-not $sql) { Stop-WithMessage 'SQL Server is still not found. Restart the PC if it was just installed, then run this again.' }
if ($sql.Status -ne 'Running') {
    Write-Host "   Starting SQL Server ($($sql.Name)); Windows will ask for permission."
    try { Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile', '-Command', "Set-Service '$($sql.Name)' -StartupType Automatic; Start-Service '$($sql.Name)'" } catch {}
    $sql = Get-Service $sql.Name
    if ($sql.Status -ne 'Running') { Stop-WithMessage "SQL Server ($($sql.Name)) is not running. Start it from Services, then run this again." }
}
$sqlServer = if ($sql.Name -eq 'MSSQLSERVER') { 'localhost' } else { '.\' + $sql.Name.Substring(6) }
Ok "SQL Server ($sqlServer)"

Step 'Setting up (secrets, database, admin account)'
& (Join-Path $PSScriptRoot 'setup-once.ps1') -Auto -SqlServer $sqlServer
if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) { Stop-WithMessage 'Setup failed (see above).' }

& (Join-Path $PSScriptRoot 'start.ps1') -Phone

$adminFile = Join-Path $root 'run\local-admin.txt'
Write-Host ''
if (Test-Path $adminFile) {
    Write-Host '   Admin sign-in (from run\local-admin.txt):' -ForegroundColor Cyan
    Get-Content $adminFile | Where-Object { $_ -match '^(Email|Password):' } | ForEach-Object { Write-Host "      $_" -ForegroundColor Cyan }
} else {
    Write-Host '   Admin sign-in: the email and password chosen during setup (dotnet user-secrets list in Backend\MuseumGuide_API).' -ForegroundColor Cyan
}
