class_name Weapons
## Waffen um 1843 aus data/combat_weapons.json (Port von UE Characters/BSWeapons).
##
## Beispiel:
##     var w := Weapons.get_def("saebel")
##     var schaden := w.damage * w.heavy_mul

const PATH := "res://data/combat_weapons.json"
const PISTOL_ID := "pistole"

## Werte einer Waffe (UE FBSWeaponDef). Laengen in cm, Zeiten in s.
class WeaponDef:
	var id := ""
	var name := ""
	## Kurzbeschreibung fuer Aufheben-Meldung und Journal.
	var desc := ""
	## Schaden des leichten Schlags (vor Hunger-/Gaben-Multiplikatoren).
	var damage := 20.0
	## Faktor des schweren Hiebs.
	var heavy_mul := 2.3
	## Reichweite in cm.
	var range_cm := 190.0
	## Mindest-Skalarprodukt zur Blickrichtung (kleiner = breiterer Bogen).
	var min_dot := 0.35
	## Pause nach einem leichten Schlag.
	var cooldown := 0.27
	## Ausholzeit des schweren Hiebs.
	var heavy_wind := 0.34
	## Ausdauer je leichtem Schlag; der schwere kostet das Doppelte plus 6.
	var stamina := 12.0
	## Taumeldauer beim Gegner (leicht), Kombo-Ende x2.5, schwer x4.
	var stagger := 0.3
	var combo_len := 3
	## false: schlaegt bewusstlos statt zu toeten (Totschlaeger).
	var lethal := true
	## Schaden gegen Ahnungslose oder von hinten.
	var backstab := 1.5
	## Schaden an der Deckung eines blockenden Gegners.
	var guard_break := 1.0
	## Blutung (Schaden pro Sekunde fuer 4 s).
	var bleed := 0.0
	## Parierfenster beim Blocken.
	var parry_window := 0.2
	## Anteil des Schadens, der beim Blocken noch durchkommt.
	var block_leak := 0.25
	## Darstellung: 0 keine, 1 Stockdegen, 2 Saebel, 3 Dolch, 4 Totschlaeger, 5 Hammer, 6 Pistole.
	var visual := 0
	## Laenge des sichtbaren Modells (cm).
	var length := 0.0

static var _all: Array[WeaponDef] = []
static var _pistol: Dictionary = {}

## Alle Waffen in Tabellenreihenfolge.
static func all() -> Array[WeaponDef]:
	_ensure()
	return _all

## Waffe zur Kennung; unbekannt = Faeuste (wie UE).
static func get_def(id: String) -> WeaponDef:
	_ensure()
	for w in _all:
		if w.id == id:
			return w
	return _all[0]

## Gibt es die Waffe?
static func exists(id: String) -> bool:
	_ensure()
	for w in _all:
		if w.id == id:
			return true
	return false

## Schaden der Pistole.
static func pistol_damage() -> float:
	_ensure()
	return float(_pistol.get("damage", 70.0))

## Reichweite der Pistole (cm).
static func pistol_range() -> float:
	_ensure()
	return float(_pistol.get("range", 1800.0))

## Ladezeit der Pistole (s).
static func pistol_reload() -> float:
	_ensure()
	return float(_pistol.get("reload", 3.0))

static func _ensure() -> void:
	if not _all.is_empty():
		return
	var root: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not root is Dictionary:
		push_error("combat_weapons.json fehlt oder ist fehlerhaft")
		var fists := WeaponDef.new()
		fists.id = "faeuste"
		_all.append(fists)
		return
	var def: Dictionary = root.get("default", {})
	_pistol = root.get("pistol", {})
	for o: Dictionary in root.get("weapons", []):
		var w := WeaponDef.new()
		var v := def.duplicate()
		v.merge(o, true)
		w.id = v.get("id", "")
		w.name = v.get("name", w.id)
		w.desc = v.get("desc", "")
		w.damage = v.damage
		w.heavy_mul = v.heavy_mul
		w.range_cm = v.range
		w.min_dot = v.min_dot
		w.cooldown = v.cooldown
		w.heavy_wind = v.heavy_wind
		w.stamina = v.stamina
		w.stagger = v.stagger
		w.combo_len = int(v.combo_len)
		w.lethal = v.lethal
		w.backstab = v.backstab
		w.guard_break = v.guard_break
		w.bleed = v.bleed
		w.parry_window = v.parry_window
		w.block_leak = v.block_leak
		w.visual = int(v.visual)
		w.length = v.length
		_all.append(w)
