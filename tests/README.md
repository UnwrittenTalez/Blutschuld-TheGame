# Tests

**Engine**: Godot 4.7.2 · **Framework**: gdUnit4 (noch nicht installiert) · **CI**: `.github/workflows/tests.yml` · **Angelegt**: 2026-12-22

Abnahme einer Portierungsphase ist der nachgebaute Selbsttest (`-- --bs-selftest`, siehe `docs/PORTIERUNG.md`).
gdUnit4 ergänzt ihn für einzelne Regeln und Formeln.

## Aufbau
- `unit/[system]/` – Formeln, Zustände, Logik
- `integration/[system]/` – systemübergreifend, Spielstände
- `smoke/` – Prüfliste für `/smoke-check`
- Screenshots und manuelle Nachweise: `production/qa/evidence/`

## Benennung
Datei `[system]_[feature]_test.gd`, Funktion `test_[szenario]_[erwartung]`.

## gdUnit4 installieren
1. Godot → Asset Store → "GdUnit4" installieren
2. Projekt → Projekteinstellungen → Plugins → GdUnit4 aktivieren, Editor neu starten
3. Prüfen: `addons/gdUnit4/bin/GdUnitCmdTool.gd` existiert (großes U)

## Ausführen
```
godot --headless --path . --import
godot --headless -s -d --remote-debug tcp://127.0.0.1:0 res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests --ignoreHeadlessMode
```
`godot` = `F:/Godot/Engine/4.7.2/Godot_v4.7.2-stable_win64_console.exe`.
Exit 0 bestanden, 100 Fehler, 101 bestanden mit Node-Lecks, 105 Testskript fehlerhaft.
`No test cases found` mit Exit 0 ist kein Bestehen.
