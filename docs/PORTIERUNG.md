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

## Assets

- Modelle: Meshy-FBX aus `<UE_5.8>/Assets/Charaktere` → glTF (Blender) → Mesh2Motion (Skelett/Animation) → `assets/characters/`.
- Poly Haven (CC0) aus `<UE_5.8>/Assets/Gratis`: glTF/Texturen direkt importierbar.
- Fab-Pakete (Ton, Tiere) sind an Unreal gebunden. Sie dürfen nur übernommen werden, wenn die Lizenz andere Engines erlaubt; **vor jeder Übernahme prüfen**.
- Eigene Texturen: `RawTextures/` aus dem UE-Projekt, neu mit Material Maker.
