# Stilblatt Blutschuld (Godot)

Nutzerauftrag 23.12.2026: alle Modelle und Texturen selbst erzeugt, einheitlich, keine Platzhalter;
wenn nicht fotorealistisch, dann stilisiert und qualitativ überzeugend.

## Richtung
Stilisiert-realistisch: richtige Proportionen und Schnitte um 1843, ruhige Flächen, keine Comic-Übertreibung.
Form und Silhouette tragen die Lesbarkeit, Farbe kommt aus wenigen Materialien je Modell.

## Proportionen (Figuren)
- Höhe 1,76 m (Mann, Faktor 1,0), etwa 7 Köpfe.
- Hände und Füße leicht kräftig (5–10 %), damit Gesten aus der Entfernung lesbar sind.

## Flächen
- Durchgehende, gelofte Flächen mit weicher Schattierung; keine sichtbar aneinandergesteckten Grundkörper.
- Harte Gegenstände: Kanten mit Fase.

## Palette (Albedo)
Gedeckte Wolltöne (Nachtblau, Umbra, Tannengrün, Weinrot, Grau), Leinen gebrochen weiß, Leder dunkelbraun,
Messing als einziger Glanz. Blutrot nur für Akzente der Spielfigur.

## Materialien
Matt (Rauheit 0,8), Leder 0,55, Messing metallisch. Gebäude und Boden: eigene prozedurale Sätze `T_BS_*`
(`Tools/make_textures.py` des UE-Projekts).

## Budgets
| Klasse | Dreiecke | Materialien |
|---|---|---|
| Figur | ≤ 25 000 (eine Fläche je Teil, ein gemeinsames Material) | 1 |
| Pferd, Droschke | ≤ 20 000 | ≤ 6 |
| Kleintier | ≤ 3 000 | ≤ 3 |
| Möbel, Requisite | ≤ 2 000 | ≤ 4 |

## Erzeugung
Blender 5.3 per Skript (`tools/asset-pipeline/`), Ergebnis als glTF nach `assets/models/`. Skripte werden mitversioniert.
