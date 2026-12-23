# Blutschuld: Portierung Unreal 5.8 → Godot 4.7.2

Entscheidung vom 22.12.2026: Das Spiel wird nach Godot portiert, damit die gewünschten Systeme direkt laufen.
Die Vorlage bleibt unverändert unter `F:\UnrealEngine\UE_5.8\Projekte\BlutschuldUE` (Stand nach Dezember-Update, Selbsttest grün).
Sie gilt als Referenz für Regeln, Zahlen und Daten. Nichts davon wird gelöscht.

## Werkzeuge und Systeme

| Wunsch | In Godot | Stand |
|---|---|---|
| Wicked Engine (Raytracing) | Godot Forward+ mit SDFGI/VoxelGI, volumetrischem Nebel, SSR. Wicked selbst ist eine eigene Engine und lässt sich nicht einbetten. | Renderer gesetzt |
| Jolt Physics | eingebaut: `physics/3d/physics_engine = "Jolt Physics"` | aktiv |
| Effekseer | `addons/effekseer` 1.80.5.1 (GDExtension) | lädt |
| Terrain3D | `addons/terrain_3d` 1.1.0 (GDExtension) | lädt |
| Voxel Tools | `addons/zylann.voxel` 1.7x (GDExtension, Transvoxel) für Gruft, Gewölbe, Kanäle, Erdarbeiten | lädt |
| Material Maker | `F:\Godot\Tools\material_maker_1_8` (Desktop, Kommandozeilen-Export) → `assets/textures/` | installiert |
| Recast Navigation | eingebaut: `NavigationServer3D` / `NavigationRegion3D` (Recast/Detour) mit RVO-Ausweichen | eingebaut |
| Mesh2Motion | Rigging/Animation der Meshy-Modelle (Web-App app.mesh2motion.org oder lokal mit Node.js 24), Asset-Seite | Nutzer |
| meshoptimizer | eingebaut: LOD-Erzeugung beim Import von glTF/FBX (Import-Option „Generate LODs“) | eingebaut |
| FastNoiseLite | eingebaut: Klasse `FastNoiseLite` (Gelände, Wald, Wetter, Voxel-Generator) | eingebaut |
| Claude Code Game Studios | Projektgerüst (`.claude/`, `project.yaml`, `design/`, `production/`) | eingerichtet, `/setup-engine` erledigt (22.12.2026) |

## Modul-Zuordnung (UE → Godot, GDScript mit Typangaben)

| UE (Zeilen) | Godot | Phase |
|---|---|---|
| `World/BSWorldLayout` (1745) | `src/world/world_layout.gd`: Grundriss Hannover 1843 als Daten | 1 |
| `World/BSWorldBuilder`, `BSBuilding`, `BSBuildUtil`, `BSMeshGen` (3700) | `src/world/`: Gebäude als `MultiMeshInstance3D`/ArrayMesh-Generator | 1 |
| `World/BSTerrain` (373) | Terrain3D + FastNoiseLite (Leinetal, Lindener/Benther Berg, Deister, Eilenriede) | 1 |
| `World/BSMaterialLibrary` (1050) + `bs_setup.py` | `ShaderMaterial`s (triplanar, Nässe) + Texturen aus `RawTextures/` und Material Maker | 1 |
| `World/BSEnvironment` (409) | `WorldEnvironment`, Nebel, Regen (GPUParticles3D/Effekseer), Mond | 1 |
| `Core/BSGameInstance`, `BSGameData` (1130) | Autoload `Game` + `Data` (Kampagne, Flags, Spielstände, JSON) | 2 |
| `Content/Data/*.json`, `Tools/make_data.py` | 1:1 übernehmen (`data/`) | 2 |
| `Characters/BSPlayerCharacter`, `BSPlayerController` (2970) | `CharacterBody3D` + Eingabe, Kamera, Kampf, Schattenschritt | 2 |
| `Characters/BSWeapons` (405) | Ressource `WeaponDef` + Tabelle | 2 |
| `Characters/BSNPC` (1776) | `CharacterBody3D` + `NavigationAgent3D` (Avoidance) | 3 |
| `Characters/BSPuppetComponent`, `BSCharacterModels` (1086) | `AnimationTree` auf Meshy/Mesh2Motion-Modellen | 3 |
| `Core/BSNightDirector` (3501) | Autoload `Director`: Nächte, Quests, Dialoge, Selbsttest | 3 |
| `World/BSCityLife` (2728) | `src/world/city_life.gd`: Menge, Stände, Kutschen, Tiere | 4 |
| `World/BSInteriors`, `BSInterior` (2140) | Innenräume; Gruft/Gewölbe als Voxel Tools | 4 |
| `World/BSBreakable` (331) | `RigidBody3D` (Jolt) + Trümmer + Effekseer-Staub | 4 |
| `World/BSParticles` (311) | Effekseer-Effekte + `GPUParticles3D` | 4 |
| `UI/BSHUD` (1213) | `CanvasLayer`/Control: HUD, Kompass, Karte, Journal | 5 |
| `Audio/BSAudio` (401) + `sounds.json` | `AudioStreamPlayer3D`-Pool, Synthese per `AudioStreamGenerator` | 5 |
| `Core/BSDevConsole`, `BSDevPilot` (856) | Entwicklerkonsole `bs …`, Autopilot | 5 |

**Abnahme je Phase:** Der UE-Selbsttest (`-BSSelfTest`) wird als `godot --headless -- --bs-selftest` nachgebaut. Dieselben `SELFTEST`-Zeilen und dieselben Sollwerte (Parade 2, Block 1, Markt Menge ~10 …) sind das Kriterium, dass eine Phase fertig ist.

## Stand Phase 1 (22.12.2026)

Gebaut: Altstadt (1660 Bauteile des Grundrisses), Materialien, Terrain3D-Gelände mit Leine und Wald, Nachtumgebung mit Regen, Flugkamera. Prüfbilder: `production/qa/evidence/p1_*.png`.

- Start: Projekt in Godot öffnen und F5. Steuerung: Linksklick fängt die Maus, WASD, Q/E runter/rauf, Shift schnell, Mausrad Tempo, Esc.
- Prüfbilder neu: `godot --path . -- --bs-shots` (`--bs-hell` hellt zum Prüfen auf).
- Gelände neu berechnen (nach Änderungen an Grundriss oder Höhen): `godot --headless --path . -s res://src/tools/build_terrain.gd`
- Grundriss-Kennzahlen: `godot --headless --path . -s res://src/core/layout_check.gd`

Noch offen gegenüber UE: Innenräume, andere Bezirke, Tageslauf, verlöschende Fensterkerzen, drehendes Mühlrad, schiefe alte Häuser, Vignette.
Das Abnahmekriterium (SELFTEST-Zeilen) prüft Spielabläufe; für Phase 1 allein gibt es in UE keine Sollwerte.

## Stand Phase 2 (22.12.2026)

Gebaut: Autoloads `Game` (`src/core/game_state.gd`, Kampagne und Speichern als JSON in `user://saves/`) und `Director` (`src/core/night_director.gd`, Phase-2-Teil: Meldungen, Schleier, Zeugen, Trefferstopp, Zeitlupe).
Daten: `data/quests.json`, `dialogs.json`, `sounds.json` 1:1 aus UE; Waffen, Gaben, Bluttraeume, Spielwerte und Gegnerwerte als JSON (Aufbau: `docs/DATEN.md`).
Spielfigur `src/characters/player_character.gd`: Bewegung, Ducken, Rennen, Ausweichen mit Konter, Schattenschritt, leichte Kombo, schwerer Hieb, Blocken/Parieren, Ausdauer, Waffenwechsel, Pistole, Zielerfassung, Blutgaben, Leichen tragen; zwei Kameras (V).
Gegner `src/characters/npc.gd`: Kampfteil von BSNPC (Treffer, Deckung, Blutung, Taumeln, Bewusstlosigkeit, Wuchtschlag, hoechstens zwei Angreifer).
Figuren und Waffen sind Platzhalter aus Grundformen, bis die eigenen Modelle (Meshy/Mesh2Motion) da sind. Pruefbilder: `production/qa/evidence/p2_*.png`.

- Steuerung wie UE: WASD, Maus, Linksklick/Q leicht, Rechtsklick/R schwer, Alt/Daumentaste blocken, Umschalt tippen = ausweichen, halten = rennen, Strg/C ducken, X Waffe, G Pistole, Mitte/T Ziel, E aufheben, 1-4 Gaben, V Kamera.
- Selbsttest: `godot --headless --path . -- --bs-selftest`. Kampfbilder: `godot --path . -- --bs-combat-shots`. Flugkamera: `-- --bs-fly`.

Abgleich mit `Saved/Logs/SelfTest.log` (UE):

| SELFTEST-Zeile | UE | Godot |
|---|---|---|
| Spieldaten | 20 Gaben, 35 Quests, 40 Dialoge, 3 Bluttraeume | gleich |
| Neues Spiel | Jakob Albers, Aussehen 1, Modell HeldM | gleich |
| Leichter Angriff 1 | Kombo 0, 90 -> 90 (Schlag vorgemerkt, Figur taumelte) | Kombo 1, 90 -> 69 |
| Leichter Angriff 2/3 | 69 -> 45, 45 -> 10 | gleich |
| Nach schwerem Hieb | Zustand 13, Leben -37, besiegt 1 | gleich |
| Ausweichen | unverwundbar=1 | gleich |
| Saebel | 90 -> 42, blutet 1, Ausdauer 85, Deckung 0, Abstand 150, Zustand 8, Sicht 1, Kombo 1 | gleich |
| Parade | 2, taumelt 1, 100 -> 100 | gleich |
| Block | 1, Wuchtschlag 0, Ausdauer 100 -> 84, blockt 0 | gleich |
| Totschlaeger | 13 -> 13, bewusstlos 1 | gleich |
| Pistole | Abstand 450, Sicht 1, Zustand 8, erfasst 1, 80 -> 10, geladen 0, Schleier 0 -> 5 | gleich |
| Nachladen / Nach dem Laden | 1 / geladen 1, Kugeln 1 | gleich |

Offen fuer spaetere Phasen: Raeume und Waffe aufheben in der Gruft (Phase 4), Naechte 2-5, Quests, Dialoge, Kuss/Biss, Wahrnehmung (Phase 3), HUD mit Uebersetzungstabellen (Phase 5).
Die Abweichung beim ersten leichten Schlag kommt aus der Gegner-KI: in UE trifft der Gegner zuerst. Die Folgewerte stimmen ueberein.

## Stand Phase 3 (23.12.2026)

Gebaut: Innenraeume der Altstadt (`src/world/interiors_layout.gd`, 14 Raeume aus UE `BSInteriors::AddAltstadt`, Tasche bei Nord -950 m, Durchgaenge mit Bedingungen),
Figuren-KI (`src/characters/npc.gd`: Passanten mit Absicht, Wachen, Lichtwache, Gebundene, Tiere, Zeugen, Leichenfund, Flucht, Bann, Puppe),
Wegfindung (freie Sicht direkt, sonst AStar2D ueber das Strassennetz des Grundrisses),
Nacht-Direktor komplett (`src/core/night_director.gd`: Uhrzeit, Hunger, Raserei, Sonne, Gasnetz, Feuer, Laternen, Bedingungen und Wirkungen, Quests, Dialoge, Geruechte, Kuss und Biss, Leichen, Durchgaenge, Ende und Tag),
HUD mit Banner, Zielen, Hinweis, Dialog, Ende und Tag (`src/ui/combat_hud.gd`). Drinnen kein Regen.
Pruefbilder: `production/qa/evidence/p3_*.png` (`godot --path . -- --bs-night-shots`). Selbsttest-Protokoll: `production/qa/selftest-p3.log`.
Neue Tasten: E sprechen/benutzen, F beissen (halten = trinken), H Blutbeutel, im Dialog 1-9 und Esc.

| SELFTEST-Zeile | UE | Godot |
|---|---|---|
| Nacht 1 Start / Ziel / nach dem Ausgang | room_gruft, Ziel "Stille deinen Hunger", Raum '' | gleich |
| Leichter Angriff 1-3 | Kombo 0 90 -> 90, 2: 69 -> 45, 3: 45 -> 10 | Kombo 0 90 -> 90, 1: 69 -> 69, 3: 45 -> 10 (Gegner trifft zuerst wie in UE; Zeitpunkt des zweiten Schlags verschoben) |
| Schwerer Hieb, Ausweichen | gleich | gleich |
| Nacht 2 mit Zielen und Wegpunkt "HINAUF ZUM KIRCHHOF" | Hauptmission '', 2 Nebenziele | gleich |
| Schenke / Eintreiber am Boden | 3 / 3 | gleich |
| Ansprechbar | Zahlen aus dem UE-Stadtleben | eigene Zahlen (Stadtleben folgt in Phase 4) |
| Gespraech mit Friedrich | Geruecht, Notizen 1 | gleich (Geruecht zufaellig gezogen) |
| Stadtleben, Markt, Rundgang | Zeilen aus Phase 4 | Platzhalter "(folgt mit Phase 4)" |
| Nacht 3 Gericht, Ballhof-Tuer, Raum, Dialog | gericht_tagt 1, Kroll 1, Tuer 1, room_ballhof, 'waisengericht' | gleich |
| Nacht 4 / 5 Hauptmission und Ziel | q04_der_name_im_blut / q05_akte_brandt | gleich |
| Waffe in der Gruft | da, aufgehoben 1, stockdegen | gleich |
| Saebel, Parade, Block, Totschlaeger, Pistole, Nachladen | wie Phase 2 | gleich |

Offen: Stadtleben, Puppen mit Animation und Einrichtung der Raeume in 3D (Phase 4), Reisen zwischen Vierteln, Hauptmenue, Uebersetzungen (Phase 5).

## Stand Phase 4, Teil 1: Stadtleben (23.12.2026)

Gebaut: `src/world/city_life.gd` (Marktstaende, Roester, Schmiede, Feuerkoerbe, Droschkenstand, Leierkasten, Bettler,
Gespraechsgruppen, Tiere, Menge, Gruesse, Stundenruf, Strauchdiebe), `src/characters/carriage.gd`, Texte und Werte in `data/city_life.json`.
Aufbau je Nacht; Figuren ueber 40 m rechnen seltener. Pruefbilder: `godot --path . -- --bs-city-shots` (`p4_*.png`).

| SELFTEST-Zeile | UE | Godot |
|---|---|---|
| Ansprechbar Buerger / Buergerin / Bettler / Schmied | 56 / 46 / 3 / 1 | 58 / 45 / 3 / 1 |
| Stadtleben Staende, Gruppen, Menge, Kutschen, Saetze | 19, 22, 0, 0, 0 | gleich |
| Markt nach 3 s Menge, Kutschen, Saetze | 10, 2, 2 | 9, 2, 2 |
| 23:20 Menge, Kutschen, Ueberfaelle, wach | 5, 3, 1, 2 | 6, 3, 1, 2 |

Die Zahlen der Menge sind Momentaufnahmen und schwanken von Lauf zu Lauf.
Teil 2 (`src/world/city_dressing.gd`): Strassengeraet, Zunftschilder, Waescheleinen, Rinnsteine, Pumpen, Anschlaege, Gaerten,
Efeu, Kaehne und Stege. Requisiten: UE 2399, Godot 2067 (UE zaehlt Zusatzteile je nach vorhandenem gescannten Modell).

Teil 3 (`interior_builder.gd`, `interior_style.gd`, `interior_furniture.gd`): Huelle, Gewoelbe/Dachstuhl/Decke, Fenster,
Tueren, alle Moebelarten aus Grundformen, Raumlichter; ohne die UE-Ersatzmodelle (eigene Modelle folgen in der Asset-Aufgabe).
Das Gelaende ist unter den Raeumen eben (sonst wuchs es durch die Boeden). Bilder: `-- --bs-room-shots` (p4_raum_*).

Teil 4 (`breakables.gd` mit `data/breakables.json`, `particles.gd`): Kisten, Saecke, Faesser und Zaunfelder als Jolt-Koerper,
zerbrechen bei Schlag, Schattenschritt und Fehlschuss (Laerm lockt Zeugen); Blut, Funken, Muendungsfeuer, Glut, Schatten,
Asche, Atem, Staub. Bild `p4_08_bruch.png`. Dazu Herdrauch aus Schornsteinen, Glut ueber den Feuern,
Funken am Amboss und Gischt.

Verschoben in die Asset-Aufgabe: Puppen mit Animation und Handlaternen/Schirme der Menge (sie haengen an den neuen Figuren).
Klaenge kommen mit Phase 5.

## Assets

- Modelle: Meshy-FBX aus `<UE_5.8>/Assets/Charaktere` → glTF (Blender) → Mesh2Motion (Skelett/Animation) → `assets/characters/`.
- Poly Haven (CC0) aus `<UE_5.8>/Assets/Gratis`: glTF/Texturen direkt importierbar.
- Fab-Pakete (Ton, Tiere) sind an Unreal gebunden. Sie dürfen nur übernommen werden, wenn die Lizenz andere Engines erlaubt; **vor jeder Übernahme prüfen**.
- Eigene Texturen: `RawTextures/` aus dem UE-Projekt, neu mit Material Maker.
