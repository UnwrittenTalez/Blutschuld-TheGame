# Maengelliste Assets und Schlussdurchgang (Stand 23.12.2026)

Geprueft ueber Bildmodi (`--bs-city-shots`, `--bs-room-shots`, `--bs-motion-shots`), Pruefstaende `tools/*_pruefstand.gd`,
gdUnit4 (77 gruen), Selbsttest und `--bs-perf`.

## Offen (sichtbar, klein)
- Gartenblaetter blass; Waffen werden beim Gehen starr an der Hand gefuehrt.
- Moebel, Karre, Bank, Leiter, Besen und Wandschirm sind gefaste Quader und Zylinder, keine eigenen Modelle.

## Noch nicht geprueft
- Schornsteinrauch im Bild, Schattenschritt/Gabenleuchten an den neuen Figuren.
- Naechte 2-5 und Gericht im Bild (nur Selbsttest).
- Bildaufnahmen vom Schiessen/Nachladen mit der neuen Figur.

## Ausserhalb der Aufgabe (spaetere Phase)
- HUD ist reiner Text (Phase 5 laut docs/PORTIERUNG.md).

## Geklaert
- Selbsttest "Nach schwerem Hieb" schwankt (-2/-26/-37; UE -37): haengt daran, wie viele leichte Treffer vorher landen und ob
  der Gegner die Figur bemerkt hat. Ablauf zeitabhaengig (docs/PORTIERUNG.md, Abweichung Phase 2); Kampfregeln unveraendert.
- Bildzeit an drei Orten: 13-25 ms (40-75 fps), rund 2000-2500 Zeichenaufrufe.

## Figuren (23.12., neu aufgebaut nach Kritik des Nutzers: offen, bis er sie abnimmt)
- Koerper, Koepfe, Haende, Kleidung entstehen jetzt als verschmolzene Formen (tools/asset-pipeline/organisch.py, koerper.py).
- Ausgebaut: gemalte Gesichtskarten (gesicht.py), Stoff- und Haartextur (stoff.py), neue Hauben/Huete/Muetze, Weste,
  Biss- und Tragehaltung, Gemaelde neu gemalt.
- Noch sichtbar: Haar und Vollbart wirken modelliert; Haaransatz leicht gezackt; Gesichter bleiben puppenhaft; Rockschoss
  ist steif; Spielerjacke wirkt nachts blauer als auf dem Pruefstand.
- Physikzeit-Anzeige in --bs-perf 85-104 ms: kann kein Mittelwert sein (Bildzeit 14-25 ms), vermutlich Spitze; offen.
