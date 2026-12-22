# Datendateien (`data/`)

Alle Werte stammen aus der UE-Fassung (Quelle steht in `_quelle` jeder Datei). Laengen in cm, Zeiten in Sekunden, Spielzeit in Spielminuten (17:00 = 1020, Zeiten vor 12 Uhr + 24 h).

| Datei | Leser | Inhalt |
|---|---|---|
| `quests.json` | `GameData` | Missionen, unveraendert aus UE (`Tools/make_data.py`). Aufbau siehe UE-Datei. |
| `dialogs.json` | `GameData` | Dialoge und Geruechte, unveraendert aus UE. |
| `sounds.json` | (Phase 5) | Ton-Zuordnung, unveraendert aus UE. |
| `blood_gifts.json` | `GameData` | `gifts`: Blutgaben, `dreams`: Bluttraeume. |
| `combat_weapons.json` | `Weapons` | Nahkampfwaffen und Pistole. |
| `combat_npc.json` | `NPC` | Werte je Figurenart und Kampfverhalten der Gegner. |
| `game_settings.json` | `BSSettings` | Spielwerte der UE-Projekteinstellungen (BSSettings.h). |

## blood_gifts.json
`gifts[]`: `id`, `vein` (schatten/wille/fleisch/erbe), `level` 1-5 (noetige Aderstufe), `name`, `desc`, `cost` (Blut), `cooldown` (s), `duration` (s), `range` (cm), `passive` (wirkt von selbst), `targeted` (braucht ein Ziel).
`dreams[]`: `id`, `title`, `text`.

## combat_weapons.json
`default`: Vorgabewerte fuer fehlende Felder. `weapons[]`: `id`, `name`, `desc`, `damage` (leichter Schlag), `heavy_mul` (Faktor schwerer Hieb), `range` (cm), `min_dot` (Trefferkegel: Skalarprodukt zur Blickrichtung), `cooldown` (s nach leichtem Schlag), `heavy_wind` (Ausholzeit s), `stamina` (je leichtem Schlag; schwer = 2x + 6), `stagger` (Taumeln s; Kombo-Ende x2.5, schwer x4), `combo_len`, `lethal` (false = bewusstlos), `backstab` (Faktor von hinten/ahnungslos), `guard_break` (Schaden an gegnerischer Deckung), `bleed` (Schaden/s fuer 4 s), `parry_window` (s), `block_leak` (Anteil, der beim Blocken durchkommt), `visual` (0 keine, 1 Stockdegen, 2 Saebel, 3 Dolch, 4 Totschlaeger, 5 Hammer, 6 Pistole), `length` (cm).
`pistol`: `id`, `damage`, `range` (cm), `reload` (s).

## combat_npc.json
`kinds.<art>` (pedestrian, bound, beggar, rat, watchman, lichtwache, vampire, ally, lamplighter, photographer): `walk_speed`, `run_speed` (cm/s), `max_health`, fuer Kaempfer `damage` (je Schlag), `guard_chance` (Wahrscheinlichkeit, Deckung zu heben), `wind_up` (Ausholzeit s), `heavy_chance` (Wuchtschlag-Anteil).
`combat`: Reichweiten (cm), Abklingzeiten (s), Deckungspunkte, hoechstens gleichzeitige Angreifer, Erholung nach Bewusstlosigkeit (Anteil der Lebenspunkte), Rueckstoss (cm/s).

## game_settings.json
Flache Schluessel wie UE BSSettings (snake_case): Zeit (`night_start_minute` usw.), Spieler (`walk_speed`, `dash_*`, `bite_range`, `heal_*` ...), Wahrnehmung, Schleier, Kamera (`top_down_arm_length`, `top_down_pitch`, `third_person_arm_length`).
