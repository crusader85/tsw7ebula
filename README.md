# EBuLa for Train Sim World 7 (v1.0.3)

An **unofficial** EBuLa (electronic timetable) display for several DB vehicles, developed on **Nürnberg – Würzburg** and tested on further routes (see table). It is drawn onto the cab's EBuLa screen, with colours adapted to each vehicle (classic DB EBuLa table).

> **Note:** This is **not the original EBuLa** and not a pre-built route timetable. The mod works with whatever data the game exposes (scheduled stops, nearby stations/junctions, upcoming speed limits, clock). Distances are therefore **relative** ("in x km"), and only locations reported by the game appear.

## Supported vehicles
| Vehicle | Route (tested) | Status |
|---|---|---|
| **BR 412 (ICE 4)** | Nürnberg – Würzburg | tested, reference vehicle |
| **BR 101** | Nürnberg – Ingolstadt | tested: live data, LZB display, 200 km/h cap |
| **ICE 1 (BR 401)** | Frankfurt scenario, Nürnberg – Ingolstadt | tested: own colour theme, display scaled to size, clock from the speedometer display |
| **S-Bahn BR 430/431** | Frankfurt S-Bahn | in testing: EBuLa with live data and dark theme works; the header clock stays empty there |
| **BR 442 (Talent 2)** | Dresden – Riesa area | in testing: EBuLa with live data and light theme works; the last known speed limit is carried up to the top of the table |
| **BR 440 (Coradia Continental)** | Nürnberg – Würzburg (RE10) | in testing: EBuLa with live data works; the look (grey theme) is still being tuned |
| **BR 143** | Dresden – Cottbus (RE18) | tested: EBuLa with live data and light theme works |
| **BR 146.2** | Dresden – Cottbus (RE18) | in testing: EBuLa with live data runs; shown on display 3 (front and rear cab) |
| **Double-deck cab car (DBpbzfa, 766.2)** | Mannheim – Kaiserslautern | tested: EBuLa with live data works |
| **Bpmmbdzf 286.3 (cab car)** | S-Bahn Nürnberg (S2) | tested: EBuLa with live data runs |
| ICE 3 (BR 403) | – | not supported: the train has no EBuLa display in the game |

Other vehicles may work too if the game uses the same EBuLa routine there. This is untested. If you try it, please post a screenshot (and the vehicle name) as an issue on GitHub and I will adapt the look to fit.

## Screenshots
![EBuLa on the ICE 4 (BR 412)](docs/images/ice4-display.jpg)

![ICE 4 cab with the EBuLa on the right display](docs/images/ice4-cab.jpg)

![BR 101 with the EBuLa](docs/images/br101-cab.jpg)

![BR 440 with the EBuLa](docs/images/br440-cab.jpg)

## Requirements
- Train Sim World 7 on PC (Xbox/Game Pass, Steam or Epic) and one of the vehicles above
- **UE4SS** (Lua mod loader), one-time install
- Tested on: Xbox/Game Pass build with UE4SS v4.0.0. Steam/Epic should work but are untested. No console support.

## Install
1. **Install UE4SS** once: download the latest release from <https://github.com/UE4SS-RE/RE-UE4SS/releases> (`UE4SS_v….zip`, not "zDEV") and extract it next to the game EXE (`TrainSimWorld-…-Shipping.exe` on Xbox, `TrainSimWorld.exe` on Steam):
   - Xbox/Game Pass: `…\XboxGames\Train Sim World- 7\Content\TS2Prototype\Binaries\WinGDK`
   - Steam/Epic: `…\Train Sim World 7\WindowsNoEditor\TS2Prototype\Binaries\Win64`
   You should now see `dwmapi.dll` and a `ue4ss` folder. Start and quit the game once.
2. Extract this ZIP and double-click **`Installieren.bat`** (finds the game folder, or asks for it, and copies the mod).
3. Start the game and load a supported vehicle. The EBuLa builds itself after a few seconds.

**Manual install:** copy `mod\EBuLa` to `…\ue4ss\Mods\` (the empty `enabled.txt` enables it).

## Controls
| Action | Effect |
|---|---|
| (nothing) | Auto-start once an EBuLa display and live data are available |
| EBuLa button **i** | Toggle the "Signal" row (default: off); the game does not simulate this button on the BR 101, use **Ctrl+Alt+S** there |
| **Ctrl+Alt+S** | Same as button "i" |
| **Ctrl+F5** | Rebuild the EBuLa manually |

After switching to the outside camera and back, or reloading a scenario, it rebuilds itself within a few seconds.

## Uninstall
Double-click `Deinstallieren.bat` (or delete `ue4ss\Mods\EBuLa`). UE4SS stays installed.

## Known limitations
Relative kilometres; only nearby locations are reported by the game; developed mainly on Nürnberg – Würzburg; text is softer on some displays (e.g. BR 430) and the display resolution cannot be raised; the LZB line only appears where the game provides LZB data (BR 412, BR 101), not on the ICE 1; on multi-track lines vehicle detection may be briefly wrong and corrects itself after a few seconds; game updates may require a mod update.

## Troubleshooting
- **Nothing shows:** press Ctrl+F5; check that `ue4ss\UE4SS.log` contains `[EBuLa] v1.0.3 geladen`.
- **UE4SS console window is annoying:** set `GuiConsoleVisible = 0` in `ue4ss\UE4SS-settings.ini`.

## Credits
Thanks to **trainsimmer67** for adding support for further vehicles.

## Disclaimer
Unofficial fan mod, not affiliated with Dovetail Games or Deutsche Bahn. Use at your own risk, no warranty. No game files are modified or redistributed. See `LICENSE.txt`.

If you like the mod, I would be happy about a coffee or so - completely voluntary, the mod stays free.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-support-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/crusader85)
