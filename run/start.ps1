# Starts the API, an Android emulator, and the app on it. See START_HERE.md
#
#   .\run\start.ps1                 # API + emulator + app
#   .\run\start.ps1 -ApiOnly        # just the API (Swagger at http://localhost:5080/swagger)
#   .\run\start.ps1 -Avd Pixel_8    # pick a specific emulator
#   .\run\start.ps1 -Phone          # API reachable from phones on the same Wi-Fi (3-start-for-phone.cmd)
param(
    [switch]$ApiOnly,
    [string]$Avd,
    [switch]$Phone
)

# Native tools (dotnet, flutter) write progress to stderr; failures are checked via $LASTEXITCODE.
$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$api = Join-Path $root 'Backend\MuseumGuide_API'
$mobile = Join-Path $root 'Mobile\museum_guide'
$apiUrl = 'http://localhost:5080'

function Step($text) { Write-Host "`n== $text" -ForegroundColor Yellow }

function Test-Api {
    try { return (Invoke-WebRequest "$apiUrl/health" -UseBasicParsing -TimeoutSec 3).StatusCode -eq 200 } catch { return $false }
}

function Test-ListensOnNetwork {
    $l = Get-NetTCPConnection -LocalPort 5080 -State Listen -ErrorAction SilentlyContinue
    return [bool]($l | Where-Object { $_.LocalAddress -in @('0.0.0.0', '::') })
}

# Phone mode: listen on all network interfaces instead of localhost only.
$launchProfile = if ($Phone) { 'http-lan' } else { 'http' }

Step 'Starting the API'
if (Test-Api) {
    Write-Host '   API already running'
    if ($Phone -and -not (Test-ListensOnNetwork)) {
        Write-Host '   !! The running API only accepts connections from this PC.' -ForegroundColor Red
        Write-Host '      Close the "Museum Guide API" window, then run 3-start-for-phone.cmd again.' -ForegroundColor Red
        return
    }
} else {
    Start-Process powershell -ArgumentList '-NoExit', '-Command', "Set-Location '$api'; `$Host.UI.RawUI.WindowTitle = 'Museum Guide API'; dotnet run --launch-profile $launchProfile" | Out-Null
    $deadline = (Get-Date).AddMinutes(3)
    while (-not (Test-Api)) {
        if ((Get-Date) -gt $deadline) { throw 'The API did not start within 3 minutes. Check the "Museum Guide API" window.' }
        Start-Sleep -Seconds 2
    }
}
Write-Host "   API:     $apiUrl"
Write-Host "   Swagger: $apiUrl/swagger"

if ($Phone) {
    Step 'Letting phones on this Wi-Fi reach the API'
    $ruleName = 'Museum Guide API'
    if (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue) {
        Write-Host '   Firewall rule already present'
    } else {
        Write-Host '   Windows will ask for administrator permission to open port 5080 for devices on your local network only.'
        $cmd = "New-NetFirewallRule -DisplayName '$ruleName' -Direction Inbound -Protocol TCP -LocalPort 5080 -RemoteAddress LocalSubnet -Action Allow -Profile Any | Out-Null"
        try {
            Start-Process powershell -Verb RunAs -Wait -ArgumentList '-NoProfile', '-Command', $cmd
        } catch {
            Write-Host '   !! Permission was not given. Phones will not be able to connect until port 5080 is allowed.' -ForegroundColor Red
        }
        if (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue) { Write-Host '   Firewall rule added (local network only)' }
    }
    $ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -match '^(10\.|172\.(1[6-9]|2\d|3[01])\.|192\.168\.)' -and $_.InterfaceAlias -notmatch 'vEthernet|VirtualBox|VMware|Loopback' } |
        Sort-Object { if ($_.InterfaceAlias -match 'Wi-?Fi|Wireless|WLAN') { 0 } else { 1 } }
    # Prefer adapters on a real network (with a router); virtual adapters have none.
    $routed = @(Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway } | ForEach-Object { $_.InterfaceIndex })
    $onNetwork = @($ips | Where-Object { $routed -contains $_.InterfaceIndex })
    if ($onNetwork) { $ips = $onNetwork }
    Write-Host ''
    Write-Host '   On the phone: open the app -> "Server address" (bottom of the welcome screen) -> type:' -ForegroundColor Cyan
    foreach ($ip in $ips) { Write-Host ("      {0}:5080      ({1})" -f $ip.IPAddress, $ip.InterfaceAlias) -ForegroundColor Cyan }
    Write-Host '   The phone and this PC must be on the same Wi-Fi. Keep the "Museum Guide API" window open.' -ForegroundColor Cyan
    $apk = Join-Path $root 'Release\MuseumGuide.apk'
    if (Test-Path $apk) { Write-Host "   App to install on the phone: $apk" -ForegroundColor Cyan }
    return
}
if ($ApiOnly) { return }

Step 'Starting the Android emulator'
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = $env:ANDROID_SDK_ROOT }
if (-not $sdk) { $sdk = (flutter config --machine | ConvertFrom-Json).'android-sdk' }
if (-not $sdk) { $sdk = "$env:LOCALAPPDATA\Android\Sdk" }
$adb = Join-Path $sdk 'platform-tools\adb.exe'
$emulator = Join-Path $sdk 'emulator\emulator.exe'

$running = (& $adb devices) -match '^emulator-\d+\s+device'
if (-not $running) {
    # Look for emulators in the configured AVD folder and the default one.
    $homes = @($env:ANDROID_AVD_HOME, "$env:USERPROFILE\.android\avd") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique
    $avds = foreach ($h in $homes) { Get-ChildItem $h -Filter *.ini | ForEach-Object { [pscustomobject]@{ Name = $_.BaseName; Home = $h } } }
    if (-not $avds) { throw 'No Android emulator found. Create one in Android Studio (Device Manager), then run this again.' }
    if ($Avd) {
        $pick = $avds | Where-Object Name -eq $Avd | Select-Object -First 1
    } else {
        $pick = $avds | Where-Object Name -eq 'museum_pixel' | Select-Object -First 1
        if (-not $pick) { $pick = $avds | Select-Object -First 1 }
    }
    if (-not $pick) { throw "Emulator '$Avd' not found. Available: $($avds.Name -join ', ')" }
    Write-Host "   Launching $($pick.Name)"
    $env:ANDROID_AVD_HOME = $pick.Home
    Start-Process $emulator -ArgumentList '-avd', $pick.Name, '-no-snapshot-save' | Out-Null
    & $adb wait-for-device
    do { Start-Sleep -Seconds 3 } until ((& $adb shell getprop sys.boot_completed 2>$null) -match '1')
}
$device = ((& $adb devices) -match '^emulator-\d+\s+device' | Select-Object -First 1).Split("`t")[0]
Write-Host "   Emulator ready: $device"

Step 'Running the app'
Push-Location $mobile
try {
    if (-not (Test-Path env\dev.json)) { throw 'env\dev.json is missing. Run .\1-setup-once.cmd first.' }
    flutter run -d $device --dart-define-from-file=env/dev.json
} finally { Pop-Location }
