# Takes the phone screenshots for Google Play.
# Connect the phone by USB with USB debugging on, open Smart TV Remote in English and run, in the B4A folder:
#   powershell -ExecutionPolicy Bypass -File capture-store.ps1
# If adb is not found, add its path:  -Adb "C:\Android\platform-tools\adb.exe"
# To take only some of them:  -Only 1,2,3
# A TV connected to adb by Wi-Fi is left out: only the USB phone is used.
param([string]$Adb = "", [string]$Only = "")

$ErrorActionPreference = "Stop"
$package = "com.abdullcadre.smarttvremote"
$root = Split-Path $PSScriptRoot -Parent
$out = Join-Path $root "docs\play-store\phone-raw"
$shot = "/sdcard/smarttvremote-shot.png"

if ($Adb -eq "") {
    $found = Get-Command adb -ErrorAction SilentlyContinue
    if ($found) { $Adb = $found.Source }
}
if ($Adb -eq "") {
    $places = @("C:\Android\platform-tools\adb.exe", "C:\Android\SDK\platform-tools\adb.exe", "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe", "$env:ANDROID_HOME\platform-tools\adb.exe")
    foreach ($place in $places) { if (($Adb -eq "") -and (Test-Path $place)) { $Adb = $place } }
}
if (($Adb -eq "") -or -not (Test-Path $Adb)) { Write-Host "adb.exe was not found. Run again with -Adb and its path; scrcpy also has one in its folder." -ForegroundColor Red; exit 1 }

# Devices by Wi-Fi have an address (192.168.1.5:5555) or a name with _adb-tls in place of a serial number
$phones = @()
$waiting = $false
foreach ($line in @(& $Adb devices)) {
    if ($line -notmatch '^(\S+)\s+(device|unauthorized|offline)\s*$') { continue }
    $serial = $Matches[1]
    $state = $Matches[2]
    if (($serial -match ':\d+$') -or ($serial -match '_adb-tls')) { continue }
    if ($state -eq "device") { $phones += $serial } else { $waiting = $true }
}
if (($phones.Count -eq 0) -and $waiting) { Write-Host "Unlock the phone, accept the USB debugging request on it and run again." -ForegroundColor Red; exit 1 }
if ($phones.Count -eq 0) { Write-Host "No phone found. Connect it by USB and turn on USB debugging in Developer options." -ForegroundColor Red; exit 1 }
if ($phones.Count -gt 1) { Write-Host "More than one phone is connected. Leave only one." -ForegroundColor Red; exit 1 }
$phone = $phones[0]
Write-Host "Phone: $phone" -ForegroundColor Green

$installed = & $Adb -s $phone shell pm list packages $package
if ("$installed" -notmatch [regex]::Escape($package)) { Write-Host "Smart TV Remote is not installed on this phone." -ForegroundColor Red; exit 1 }
& $Adb -s $phone shell monkey -p $package -c android.intent.category.LAUNCHER 1 | Out-Null

New-Item -ItemType Directory -Force $out | Out-Null

$screens = @(
    @("1-remote", "Remote, connected to the TV (dark theme)"),
    @("2-touchpad", "Touchpad"),
    @("3-tools", "Tools"),
    @("4-marquee", "Tools > Marquee, with a short text of yours and its preview"),
    @("5-keyboard", "Tools > Keyboard, with a text typed"),
    @("6-files", "Tools > Files, in a folder without private files"),
    @("7-settings", "Settings"),
    @("8-light", "Settings > Light; then Remote")
)
Write-Host "Prepare the app first:" -ForegroundColor Yellow
Write-Host "  1. In Settings, choose English and Dark."
Write-Host "  2. Connect to the TV, so that its name shows at the top."
Write-Host "  3. Keep the phone upright and turn on Do not disturb. Show no private names or files."
Write-Host "Google Play needs at least 2; with 4 or more the app can be promoted."
Read-Host "Press Enter when it is ready" | Out-Null
$wanted = @($Only -split "[, ]+" | Where-Object { $_ -ne "" })
$saved = 0
foreach ($screen in $screens) {
    if (($wanted.Count -gt 0) -and ($wanted -notcontains $screen[0].Substring(0, 1))) { continue }
    $answer = Read-Host "Show on the phone: $($screen[1]). Press Enter to take it, or S to skip"
    if ($answer -eq "s") { continue }
    $file = Join-Path $out "$($screen[0]).png"
    & $Adb -s $phone shell screencap -p $shot
    if ($LASTEXITCODE -eq 0) { & $Adb -s $phone pull $shot $file | Out-Null }
    if ($LASTEXITCODE -ne 0) { Write-Host "  NOT saved. Check the cable and run again with -Only $($screen[0].Substring(0, 1))" -ForegroundColor Red; continue }
    $saved++
    Write-Host "  saved $($screen[0]).png" -ForegroundColor Green
}
& $Adb -s $phone shell rm -f $shot
Write-Host "Done: $saved saved in $out"
