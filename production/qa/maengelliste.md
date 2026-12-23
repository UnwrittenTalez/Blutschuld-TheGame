# Maengelliste Assets und Schlussdurchgang (Stand 23.12.2026)

Geprueft ueber Bildmodi (`--bs-city-shots`, `--bs-room-shots`, `--bs-motion-shots`), Pruefstaende `tools/*_pruefstand.gd`,
gdUnit4 (77 gruen), Selbsttest und `--bs-perf`.

## Offen (sichtbar, klein)
- Gesichter wirken im blauen Nachtlicht sehr blass; alle Figuren teilen zwei Gesichtsformen.
- Schlaefenhaar gestuft; Katze und Ratte in den Proportionen grob; Gartenblaetter blass.
- Offenes Haar von hinten eine glatte Flaeche.
- Moebel, Karre, Bank, Leiter, Besen und Wandschirm sind gefaste Quader und Zylinder, keine eigenen Modelle.
- Waffen werden beim Gehen starr an der Hand gefuehrt.

## Noch nicht geprueft
- Schornsteinrauch im Bild, Schattenschritt/Gabenleuchten an den neuen Figuren.
- Naechte 2-5 und Gericht im Bild (nur Selbsttest).
- Bildaufnahmen vom Schiessen/Nachladen mit der neuen Figur.

## Ausserhalb der Aufgabe (spaetere Phase)
- HUD ist reiner Text (Phase 5 laut docs/PORTIERUNG.md).

## Geklaert
- Selbsttest "Nach schwerem Hieb" meldet -37 (UE-Soll, Hinterhalt x1,5) oder -2: haengt daran, ob der Testgegner die
  Figur zum Zeitpunkt des Hiebs schon bemerkt hat. Beides regelkonform.
- Bildzeit an drei Orten: 13-25 ms (40-75 fps), rund 2000-2500 Zeichenaufrufe.
