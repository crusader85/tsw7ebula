# EBuLa ICE 4 – Train Sim World 7 (Version 1.0.0)

Eine **inoffizielle** EBuLa-Anzeige für den **DB BR 412 (ICE 4)**, entwickelt auf **Nürnberg – Würzburg**.
Sie erscheint auf dem EBuLa-Display im Führerstand, im Look des ICE 4 (blaue Oberfläche, klassische DB-EBuLa-Tabelle).

> **Wichtig:** Das ist **nicht die Original-EBuLa** und kein fertiger Streckenfahrplan. Die Mod arbeitet mit den Daten, die das Spiel liefert (Fahrplanhalte, Betriebsstellen im Streckenumfeld, Geschwindigkeitsbeschränkungen voraus, Uhrzeit). Dadurch sind Kilometerangaben **relativ** („in x km"), und es erscheinen nur die Betriebsstellen, die das Spiel meldet – nicht jede Zeile der echten Papier-/Digital-EBuLa.

## Was die EBuLa zeigt
- Kopf: Zugnummer, Fahrtziel, Datum, Uhrzeit, „Nächster Halt", nächste Geschwindigkeitsänderung („in 2,7 km: 150 km/h")
- Tabelle von unten nach oben gelesen (wie im echten Gerät): Entfernung, Geschwindigkeitsband mit Balken und Zahlen, Betriebsstellen und Halte mit Ankunft/Abfahrt (Soll)
- Statuszeile: nächster Halt, Soll-Ankunft und Restzeit (negativ = verspätet)
- Optional: Zeile „Signal" mit Entfernung zum nächsten Signal

## Voraussetzungen
- Train Sim World 7 (PC: Xbox/Game Pass, Steam oder Epic), Route Nürnberg – Würzburg und BR 412
- **UE4SS** (Lua-Mod-Loader), einmalig – siehe unten
- Getestet mit: Xbox-/Game-Pass-Version und UE4SS v4.0.0. Steam/Epic: sollte funktionieren, ist aber noch nicht getestet.
- Konsolen (Xbox Series, PlayStation) werden nicht unterstützt.

## Installation
1. **UE4SS installieren** (nur einmal): neueste Version von <https://github.com/UE4SS-RE/RE-UE4SS/releases> laden (Datei `UE4SS_v….zip`, nicht „zDEV") und den Inhalt in den Ordner entpacken, in dem die `TrainSimWorld-…-Shipping.exe` liegt:
   - Xbox/Game Pass: `…\XboxGames\Train Sim World- 7\Content\TS2Prototype\Binaries\WinGDK`
   - Steam/Epic: `…\Train Sim World 7\WindowsNoEditor\TS2Prototype\Binaries\Win64`
   Danach liegen dort `dwmapi.dll` und der Ordner `ue4ss`. Das Spiel einmal starten und beenden.
2. ZIP dieser Mod entpacken und **`Installieren.bat`** doppelklicken. Der Installer findet den Spielordner selbst (sonst fragt er danach) und kopiert die Mod.
3. Spiel starten, BR 412 laden. Nach ein paar Sekunden baut sich die EBuLa von selbst auf.

**Manuelle Installation:** Ordner `mod\EBuLa` nach `…\ue4ss\Mods\` kopieren (die leere Datei `enabled.txt` im Ordner aktiviert die Mod).

## Bedienung
| Aktion | Wirkung |
|---|---|
| (nichts) | Autostart, sobald ein BR-412-Display und Live-Daten da sind |
| Taste **i** auf der EBuLa | Signalzeile ein/aus (Standard: aus) |
| **Strg+Alt+S** | wie Taste „i" |
| **Strg+F5** | EBuLa manuell neu aufbauen (falls sie einmal fehlt) |

Nach einem Wechsel der Außenkamera oder dem Neuladen des Szenarios baut sich die EBuLa nach einigen Sekunden selbst wieder auf.

## Deinstallation
`Deinstallieren.bat` doppelklicken (oder den Ordner `EBuLa` aus `ue4ss\Mods` löschen). UE4SS bleibt installiert.

## Bekannte Einschränkungen
- Kilometer sind relativ zur aktuellen Position, nicht absolut wie auf der echten EBuLa.
- Nur der Nahbereich liefert Betriebsstellen; weiter entfernte Halte erscheinen mit der Entfernung, die das Spiel-HUD angibt.
- Entwickelt und getestet nur mit dem BR 412 auf Nürnberg – Würzburg; andere Strecken/Fahrtrichtungen können Lücken zeigen.
- Nach Spiel-Updates kann sich intern etwas ändern, dann ist ein Mod-Update nötig.

## Fehlersuche
- **Nichts erscheint:** Strg+F5 drücken. Prüfen, ob in `ue4ss\UE4SS.log` die Zeile `[EBuLa] v1.0.0 geladen` steht. Fehlt sie, ist UE4SS oder die Mod nicht korrekt installiert.
- **UE4SS-Konsolenfenster stört:** In `ue4ss\UE4SS-settings.ini` den Wert `GuiConsoleVisible = 0` setzen.
- **Spiel startet nicht mehr nach einem Update:** Mod/UE4SS vorübergehend entfernen (`dwmapi.dll` umbenennen) und auf ein Update warten.

## Haftung und Lizenz
Inoffizielle Fan-Mod, nicht mit Dovetail Games oder der Deutschen Bahn verbunden. Nutzung auf eigene Verantwortung, ohne Gewähr. Es werden keine Spieldateien verändert oder weitergegeben; die Mod liest nur Spielwerte und zeichnet auf dem EBuLa-Display. Siehe `LICENSE.txt`.

Wenn dir die Mod gefällt, freue ich mich über einen Kaffee oder so – ganz freiwillig, die Mod bleibt kostenlos.

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-unterst%C3%BCtzen-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/crusader85)
