# EBuLa für Train Sim World 7 (Version 1.0.3)

Eine **inoffizielle** EBuLa-Anzeige für mehrere DB-Fahrzeuge, entwickelt auf **Nürnberg – Würzburg** und getestet auf weiteren Strecken (siehe Tabelle).
Sie erscheint auf dem EBuLa-Display im Führerstand, jeweils an die Farben des Fahrzeugs angepasst (klassische DB-EBuLa-Tabelle).

> **Wichtig:** Das ist **nicht die Original-EBuLa** und kein fertiger Streckenfahrplan. Die Mod arbeitet mit den Daten, die das Spiel liefert (Fahrplanhalte, Betriebsstellen im Streckenumfeld, Geschwindigkeitsbeschränkungen voraus, Uhrzeit). Dadurch sind Kilometerangaben **relativ** („in x km"), und es erscheinen nur die Betriebsstellen, die das Spiel meldet – nicht jede Zeile der echten Papier-/Digital-EBuLa.

## Was die EBuLa zeigt
- Kopf: Zugnummer, Fahrtziel, Datum, Uhrzeit, „Nächster Halt", nächste Geschwindigkeitsänderung („in 2,7 km: 150 km/h")
- Tabelle von unten nach oben gelesen (wie im echten Gerät): Entfernung, Geschwindigkeitsband mit Balken und Zahlen, Betriebsstellen und Halte mit Ankunft/Abfahrt (Soll)
- Statuszeile: nächster Halt, Soll-Ankunft und Restzeit (negativ = verspätet)
- Optional: Zeile „Signal" mit Entfernung zum nächsten Signal
- Auf BR 412 und BR 101 bei aktiver LZB: Kopfzeile „LZB 100 in 2,9 km" (Ziel-Geschwindigkeit und -Entfernung)
- Geschwindigkeitsband zeigt auch Signal- und Streckenlimits aus der HUD-Leiste (z. B. 80) und kappt Werte über der Höchstgeschwindigkeit des Fahrzeugs

## Unterstützte Fahrzeuge
| Fahrzeug | Strecke (getestet) | Stand |
|---|---|---|
| **BR 412 (ICE 4)** | Nürnberg – Würzburg | getestet, Referenzfahrzeug |
| **BR 101** | Nürnberg – Ingolstadt | getestet: Live-Daten, LZB-Anzeige, Höchstgeschwindigkeit 200 km/h |
| **ICE 1 (BR 401)** | Frankfurt-Szenario, Nürnberg – Ingolstadt | getestet: eigenes Farbschema, Display wird auf die Größe angepasst, Uhr aus dem Tacho-Display |
| **S-Bahn BR 430/431** | Frankfurt S-Bahn | in Erprobung: EBuLa mit Live-Daten und dunklem Farbschema läuft; die Uhr in der Kopfzeile bleibt dort leer |
| **BR 442 (Talent 2)** | Raum Dresden – Riesa | in Erprobung: EBuLa mit Live-Daten und hellem Farbschema läuft; die letzte bekannte Begrenzung wird bis zum oberen Tabellenrand weitergezogen |
| **BR 440 (Coradia Continental)** | Nürnberg – Würzburg (RE10) | in Erprobung: EBuLa mit Live-Daten läuft; das Aussehen (graues Farbschema) wird noch abgestimmt |
| **BR 143** | Dresden – Cottbus (RE18) | getestet: EBuLa mit Live-Daten und hellem Farbschema läuft |
| **BR 146.2** | Dresden – Cottbus (RE18) | in Erprobung: EBuLa mit Live-Daten läuft; erscheint auf Display 3 (vorderer und hinterer Führerstand) |
| **Doppelstock-Steuerwagen (DBpbzfa, 766.2)** | Mannheim – Kaiserslautern | getestet: EBuLa mit Live-Daten läuft |
| **Bpmmbdzf 286.3 (Steuerwagen)** | S-Bahn Nürnberg (S2) | getestet: EBuLa mit Live-Daten läuft |
| ICE 3 (BR 403) | – | nicht unterstützt: der Zug hat im Spiel kein EBuLa-Display |

Andere Fahrzeuge können ebenfalls funktionieren, wenn das Spiel dort dieselbe EBuLa-Routine verwendet. Das ist nicht getestet. Wenn du es ausprobierst: gern einen Screenshot (und das Fahrzeug) als Issue auf GitHub posten, dann passe ich das Aussehen passend an.

## Screenshots
![EBuLa im ICE 4 (BR 412)](docs/images/ice4-display.jpg)

![ICE-4-Führerstand mit der EBuLa auf dem rechten Display](docs/images/ice4-cab.jpg)

![BR 101 mit der EBuLa](docs/images/br101-cab.jpg)

![BR 440 mit der EBuLa](docs/images/br440-cab.jpg)

## Voraussetzungen
- Train Sim World 7 (PC: Xbox/Game Pass, Steam oder Epic) und eines der oben genannten Fahrzeuge
- **UE4SS** (Lua-Mod-Loader), einmalig – siehe unten
- Getestet mit: Xbox-/Game-Pass-Version und UE4SS v4.0.0. Steam/Epic: sollte funktionieren, ist aber noch nicht getestet.
- Konsolen (Xbox Series, PlayStation) werden nicht unterstützt.

## Installation
1. **UE4SS installieren** (nur einmal): neueste Version von <https://github.com/UE4SS-RE/RE-UE4SS/releases> laden (Datei `UE4SS_v….zip`, nicht „zDEV") und den Inhalt in den Ordner entpacken, in dem die Spiel-EXE liegt (Xbox: `TrainSimWorld-…-Shipping.exe`, Steam: `TrainSimWorld.exe` im Ordner `Binaries\Win64`):
   - Xbox/Game Pass: `…\XboxGames\Train Sim World- 7\Content\TS2Prototype\Binaries\WinGDK`
   - Steam/Epic: `…\Train Sim World 7\WindowsNoEditor\TS2Prototype\Binaries\Win64`
   Danach liegen dort `dwmapi.dll` und der Ordner `ue4ss`. Das Spiel einmal starten und beenden.
2. ZIP dieser Mod entpacken und **`Installieren.bat`** doppelklicken. Der Installer findet den Spielordner selbst (sonst fragt er danach) und kopiert die Mod.
3. Spiel starten, ein unterstütztes Fahrzeug laden. Nach ein paar Sekunden baut sich die EBuLa von selbst auf.

**Manuelle Installation:** Ordner `mod\EBuLa` nach `…\ue4ss\Mods\` kopieren (die leere Datei `enabled.txt` im Ordner aktiviert die Mod).

## Bedienung
| Aktion | Wirkung |
|---|---|
| (nichts) | Autostart, sobald ein EBuLa-Display und Live-Daten da sind |
| Taste **i** auf der EBuLa | Signalzeile ein/aus (Standard: aus); auf der BR 101 simuliert das Spiel die Taste nicht, dort **Strg+Alt+S** nutzen |
| **Strg+Alt+S** | wie Taste „i" |
| **Strg+F5** | EBuLa manuell neu aufbauen (falls sie einmal fehlt) |

Nach einem Wechsel der Außenkamera oder dem Neuladen des Szenarios baut sich die EBuLa nach einigen Sekunden selbst wieder auf.

## Deinstallation
`Deinstallieren.bat` doppelklicken (oder den Ordner `EBuLa` aus `ue4ss\Mods` löschen). UE4SS bleibt installiert.

## Bekannte Einschränkungen
- Kilometer sind relativ zur aktuellen Position, nicht absolut wie auf der echten EBuLa.
- Nur der Nahbereich liefert Betriebsstellen; weiter entfernte Halte erscheinen mit der Entfernung, die das Spiel-HUD angibt.
- Entwickelt vor allem auf Nürnberg – Würzburg; andere Strecken und Fahrtrichtungen können Lücken zeigen.
- Die Schrift ist auf einzelnen Displays (z. B. BR 430) weicher als im Original, die Auflösung der Anzeige lässt sich nicht erhöhen.
- Die LZB-Zeile erscheint nur, wo das Spiel LZB-Daten liefert (BR 412, BR 101); beim ICE 1 ist sie nicht belegt.
- Auf mehrgleisigen Strecken kann die Fahrzeugerkennung kurz danebenliegen; sie korrigiert sich nach einigen Sekunden.
- Nach Spiel-Updates kann sich intern etwas ändern, dann ist ein Mod-Update nötig.

## Fehlersuche
- **Nichts erscheint:** Strg+F5 drücken. Prüfen, ob in `ue4ss\UE4SS.log` die Zeile `[EBuLa] v1.0.3 geladen` steht. Fehlt sie, ist UE4SS oder die Mod nicht korrekt installiert.
- **UE4SS-Konsolenfenster stört:** In `ue4ss\UE4SS-settings.ini` den Wert `GuiConsoleVisible = 0` setzen.
- **Spiel startet nicht mehr nach einem Update:** Mod/UE4SS vorübergehend entfernen (`dwmapi.dll` umbenennen) und auf ein Update warten.

## Mitwirkende
Danke an **trainsimmer67** für die Unterstützung weiterer Fahrzeuge.

## Haftung und Lizenz
Inoffizielle Fan-Mod, nicht mit Dovetail Games oder der Deutschen Bahn verbunden. Nutzung auf eigene Verantwortung, ohne Gewähr. Es werden keine Spieldateien verändert oder weitergegeben; die Mod liest nur Spielwerte und zeichnet auf dem EBuLa-Display. Siehe `LICENSE.txt`.

Wenn dir die Mod gefällt, freue ich mich über einen Kaffee oder so – ganz freiwillig, die Mod bleibt kostenlos.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-unterst%C3%BCtzen-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/crusader85)
