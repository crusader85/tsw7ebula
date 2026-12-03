# EBuLa for the ICE 4 – Train Sim World 7 (v1.0.0)

An **unofficial** EBuLa (electronic timetable) display for the **DB BR 412 (ICE 4)**, developed on **Nürnberg – Würzburg**. It is drawn onto the cab's EBuLa screen in the ICE 4 look (blue theme, classic DB EBuLa table).

> **Note:** This is **not the original EBuLa** and not a pre-built route timetable. The mod works with whatever data the game exposes (scheduled stops, nearby stations/junctions, upcoming speed limits, clock). Distances are therefore **relative** ("in x km"), and only locations reported by the game appear.

## Requirements
- Train Sim World 7 on PC (Xbox/Game Pass, Steam or Epic), Nürnberg – Würzburg route, BR 412
- **UE4SS** (Lua mod loader), one-time install
- Tested on: Xbox/Game Pass build with UE4SS v4.0.0. Steam/Epic should work but are untested. No console support.

## Install
1. **Install UE4SS** once: download the latest release from <https://github.com/UE4SS-RE/RE-UE4SS/releases> (`UE4SS_v….zip`, not "zDEV") and extract it next to `TrainSimWorld-…-Shipping.exe`:
   - Xbox/Game Pass: `…\XboxGames\Train Sim World- 7\Content\TS2Prototype\Binaries\WinGDK`
   - Steam/Epic: `…\Train Sim World 7\WindowsNoEditor\TS2Prototype\Binaries\Win64`
   You should now see `dwmapi.dll` and a `ue4ss` folder. Start and quit the game once.
2. Extract this ZIP and double-click **`Installieren.bat`** (finds the game folder, or asks for it, and copies the mod).
3. Start the game and load the BR 412. The EBuLa builds itself after a few seconds.

**Manual install:** copy `mod\EBuLa` to `…\ue4ss\Mods\` (the empty `enabled.txt` enables it).

## Controls
| Action | Effect |
|---|---|
| (nothing) | Auto-start once a BR 412 display and live data are available |
| EBuLa button **i** | Toggle the "Signal" row (default: off) |
| **Ctrl+Alt+S** | Same as button "i" |
| **Ctrl+F5** | Rebuild the EBuLa manually |

After switching to the outside camera and back, or reloading a scenario, it rebuilds itself within a few seconds.

## Uninstall
Double-click `Deinstallieren.bat` (or delete `ue4ss\Mods\EBuLa`). UE4SS stays installed.

## Known limitations
Relative kilometres; only nearby locations are reported by the game; tested only with the BR 412 on Nürnberg – Würzburg; game updates may require a mod update.

## Troubleshooting
- **Nothing shows:** press Ctrl+F5; check that `ue4ss\UE4SS.log` contains `[EBuLa] v1.0.0 geladen`.
- **UE4SS console window is annoying:** set `GuiConsoleVisible = 0` in `ue4ss\UE4SS-settings.ini`.

## Disclaimer
Unofficial fan mod, not affiliated with Dovetail Games or Deutsche Bahn. Use at your own risk, no warranty. No game files are modified or redistributed. See `LICENSE.txt`.

If you like the mod, I would be happy about a coffee or so - completely voluntary, the mod stays free.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-support-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/crusader85)
