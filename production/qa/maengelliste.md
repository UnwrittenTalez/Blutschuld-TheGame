# Maengelliste Assets und Schlussdurchgang (Stand 23.12.2026)

Geprueft ueber Bildmodi (`--bs-city-shots`, `--bs-room-shots`, `--bs-motion-shots`), Pruefstaende `tools/*_pruefstand.gd`,
gdUnit4 (77 gruen), Selbsttest und `--bs-perf`.

## Offen (sichtbar, klein)
- Figuren bleiben stilisiert: Haar ohne einzelne Haare, Gesichter glatt und ernst (keine Mimik).
- Schattenschritt und Schattengestalt sind schlichte dunkle Wolken; Schornsteinrauch ist im Bild nur schwach.
- Schrift "TRAU KEINEM HOF" an der Kapelle wird von Mauervorspruengen angeschnitten.
- Ein Physiktakt braucht gelegentlich bis 23 ms (Ursache nur vermutet: neue Passanten); kein Bild ueber 40 ms.

## Noch nicht geprueft
- Bank, Karre, Leiter und Besen an einer Hauswand im Spiel (nur Pruefstand).
- Bewegungen nur in Einzelbildern beurteilt, nicht im Bewegtbild.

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
- 24.12.: Haar neu gefuehrt (Frau: vom Scheitel), Haaransatz, Lider, Kiefer, Nase, Ohren, Rockkragen, Muetzenschirm,
  Rockschoss (Saum und Bewegung), blaue Stoffe nachts gedaempft, Gemaelde neu.
- 24.12.: Ruckler bis 180 ms behoben (Wegsuche); --bs-perf meldet jetzt Ausreisser. Bildzeit 7-9 ms.
- 24.12.: Bank, Karre, Leiter, Besen als echte Formen (turned_mesh.gd, tools/geraet_pruefstand.gd); Gartenblaetter gruener.
- 24.12.: Haaransatz der Frauen, Hemdbrust, Ohren, Vollbart, Sarg, Himmelbett, Pritsche, Ladehaltung, nahe Regentropfen.
