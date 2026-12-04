# EBuLa fuer Train Sim World 7 - Installer
# Aufruf: Installieren.bat (Doppelklick) oder  powershell -ExecutionPolicy Bypass -File install.ps1 [-Uninstall] [-GameDir "Pfad"]
param(
    [switch]$Uninstall,
    [string]$GameDir = ""
)
$ErrorActionPreference = "Stop"
$ModName = "EBuLa"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Src = Join-Path $Here "mod\$ModName"

function Say($t, $c = "White") { Write-Host $t -ForegroundColor $c }

# ---- Steam-Bibliotheken ermitteln (Registry + libraryfolders.vdf) ----
function Get-SteamLibraries {
    $libs = @()
    $steam = $null
    foreach ($k in @("HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam")) {
        try {
            $p = Get-ItemProperty -Path $k -ErrorAction Stop
            foreach ($n in @("SteamPath", "InstallPath")) { if (-not $steam -and $p.$n) { $steam = $p.$n } }
        } catch { }
    }
    if ($steam) {
        $steam = $steam -replace "/", "\"
        $libs += (Join-Path $steam "steamapps\common")
        $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
        if (Test-Path $vdf) {
            foreach ($line in (Get-Content $vdf)) {
                if ($line -match '"path"\s+"([^"]+)"') {
                    $libs += (Join-Path ($Matches[1] -replace "\\\\", "\") "steamapps\common")
                }
            }
        }
    }
    return ($libs | Select-Object -Unique)
}

# ---- Spiel-EXE erkennen: Xbox = TrainSimWorld-WinGDK-Shipping.exe, Steam = TrainSimWorld.exe (Win64) ----
function Get-GameExe($dir) {
    Get-ChildItem -Path $dir -File -Filter "TrainSimWorld*.exe" -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match '^TrainSimWorld(-[A-Za-z0-9]+-Shipping)?\.exe$' }
}

# ---- Spielordner suchen (Ordner mit der Spiel-EXE) ----
function Find-GameDirs {
    $found = @()
    $roots = @()
    foreach ($l in (Get-SteamLibraries)) { $roots += $l }
    foreach ($d in (Get-PSDrive -PSProvider FileSystem)) {
        $roots += (Join-Path $d.Root "XboxGames")
        $roots += (Join-Path $d.Root "SteamLibrary\steamapps\common")
        $roots += (Join-Path $d.Root "Steam\steamapps\common")
        $roots += (Join-Path $d.Root "Program Files (x86)\Steam\steamapps\common")
        $roots += (Join-Path $d.Root "Program Files\Epic Games")
    }
    foreach ($r in $roots) {
        if (-not (Test-Path $r)) { continue }
        Get-ChildItem -Path $r -Directory -Filter "Train Sim World*" -ErrorAction SilentlyContinue | ForEach-Object {
            Get-ChildItem -Path $_.FullName -Recurse -Depth 7 -Filter "TrainSimWorld*.exe" -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^TrainSimWorld(-[A-Za-z0-9]+-Shipping)?\.exe$' } | ForEach-Object {
                $found += $_.DirectoryName
            }
        }
    }
    return ($found | Select-Object -Unique)
}

Say ""
Say "=== EBuLa fuer Train Sim World 7 ===" Cyan
Say ""

if ($GameDir -eq "") {
    $dirs = @(Find-GameDirs)
    if ($dirs.Count -eq 1) {
        $GameDir = $dirs[0]
    } elseif ($dirs.Count -gt 1) {
        Say "Mehrere Installationen gefunden:"
        for ($i = 0; $i -lt $dirs.Count; $i++) { Say ("  [{0}] {1}" -f ($i + 1), $dirs[$i]) }
        $n = Read-Host "Nummer waehlen"
        $GameDir = $dirs[[int]$n - 1]
    } else {
        Say "Spielordner nicht automatisch gefunden." Yellow
        Say "Gib den Ordner an, in dem die Spiel-EXE liegt"
        Say "(Xbox/Game Pass: ...\XboxGames\Train Sim World- 7\Content\TS2Prototype\Binaries\WinGDK)"
        Say "(Steam:          ...\steamapps\common\Train Sim World 7\WindowsNoEditor\TS2Prototype\Binaries\Win64)"
        $GameDir = Read-Host "Pfad"
    }
}
$GameDir = $GameDir.Trim('"').TrimEnd('\')
if (-not (Get-GameExe $GameDir)) {
    Say "FEHLER: In '$GameDir' liegt keine Spiel-EXE (TrainSimWorld.exe bzw. TrainSimWorld-...-Shipping.exe)." Red
    exit 1
}
Say "Spielordner: $GameDir" Green

# ---- UE4SS suchen (neues Layout: ue4ss\, altes Layout: direkt im Ordner) ----
$ModsDir = $null
if (Test-Path (Join-Path $GameDir "ue4ss\UE4SS.dll")) { $ModsDir = Join-Path $GameDir "ue4ss\Mods" }
elseif (Test-Path (Join-Path $GameDir "UE4SS.dll"))   { $ModsDir = Join-Path $GameDir "Mods" }

if (-not $ModsDir -and -not $Uninstall) {
    Say ""
    Say "UE4SS ist in diesem Spielordner NICHT installiert." Yellow
    Say "Bitte zuerst installieren (einmalig):"
    Say "  1. https://github.com/UE4SS-RE/RE-UE4SS/releases  -> neueste Version (UE4SS_v*.zip, nicht 'zDEV')"
    Say "  2. ZIP-Inhalt in diesen Ordner entpacken: $GameDir"
    Say "     (dwmapi.dll und der Ordner 'ue4ss' muessen neben der Spiel-EXE liegen)"
    Say "  3. Spiel einmal starten und wieder beenden, dann diesen Installer erneut ausfuehren."
    exit 1
}
if (-not $ModsDir) { Say "UE4SS nicht gefunden - nichts zu entfernen." Yellow; exit 0 }

if (Get-Process -Name "TrainSimWorld*" -ErrorAction SilentlyContinue) {
    Say "Hinweis: Train Sim World laeuft gerade. Fuer die Aenderung bitte das Spiel beenden und neu starten." Yellow
}

$Target = Join-Path $ModsDir $ModName
$ModsTxt = Join-Path $ModsDir "mods.txt"

if ($Uninstall) {
    if (Test-Path $Target) { Remove-Item -Recurse -Force $Target; Say "Mod-Ordner entfernt." Green }
    if (Test-Path $ModsTxt) {
        $lines = Get-Content $ModsTxt | Where-Object { $_ -notmatch "^\s*$ModName\s*:" }
        Set-Content -Path $ModsTxt -Value $lines
        Say "Eintrag in mods.txt entfernt." Green
    }
    Say ""
    Say "Fertig. EBuLa wurde deinstalliert (UE4SS bleibt installiert)." Green
    exit 0
}

# ---- Installieren ----
if (-not (Test-Path $Src)) { Say "FEHLER: Mod-Dateien fehlen ($Src). ZIP vollstaendig entpackt?" Red; exit 1 }
if (Test-Path $Target) { Remove-Item -Recurse -Force $Target }
New-Item -ItemType Directory -Force -Path $Target | Out-Null
Copy-Item -Recurse -Force (Join-Path $Src "*") $Target
Say "Mod kopiert nach: $Target" Green

# mods.txt: Eintrag vor dem Keybinds-Block ergaenzen (falls Datei existiert)
if (Test-Path $ModsTxt) {
    $lines = @(Get-Content $ModsTxt)
    if (-not ($lines | Where-Object { $_ -match "^\s*$ModName\s*:" })) {
        $out = @(); $done = $false
        foreach ($l in $lines) {
            if (-not $done -and $l -match "^\s*;\s*Built-in keybinds") { $out += "$ModName : 1"; $out += ""; $done = $true }
            $out += $l
        }
        if (-not $done) { $out += "$ModName : 1" }
        Set-Content -Path $ModsTxt -Value $out
        Say "In mods.txt eingetragen." Green
    }
}

Say ""
Say "Fertig! So geht es weiter:" Cyan
Say "  1. Train Sim World 7 starten, ein unterstuetztes Fahrzeug (BR 412, BR 101, ICE 1, BR 430/431) laden."
Say "  2. Die EBuLa baut sich nach ein paar Sekunden von selbst auf."
Say "  3. Falls nicht: Strg+F5. Taste 'i' auf der EBuLa schaltet die Signalzeile um."
Say ""
