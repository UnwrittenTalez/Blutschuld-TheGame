class_name GameData
extends RefCounted
## Statische Spieldaten: Gaben, Blutträume, Quests, Dialoge, Gerüchte (Port von UE Core/BSGameData).
## Quests und Dialoge kommen unverändert aus data/quests.json und data/dialogs.json.
##
## Beispiel:
##     var d := GameData.new()
##     d.load_all()
##     var q := d.quest("q01_asche_im_kirchhof")

const DIR := "res://data/"

## Bedingung, z. B. {"type":"blood_min","value":40} oder {"type":"flag","flag":"haller_offen"}.
class Cond:
	var type := ""
	var s := ""
	var f := 0.0

## Wirkung, z. B. {"op":"add_debt","party":"Dr. Haller"}; alle Werte als Text wie in UE.
class Effect:
	var op := ""
	var a: Dictionary = {}

	## Textwert zum Schluessel.
	func get_s(key: String, def: String = "") -> String:
		return String(a.get(key, def))

	## Zahlenwert zum Schluessel.
	func num(key: String, def: float = 0.0) -> float:
		return String(a[key]).to_float() if a.has(key) else def

	## Wahrheitswert zum Schluessel ("true" oder "1").
	func boolean(key: String, def: bool = false) -> bool:
		if not a.has(key):
			return def
		var v := String(a[key]).to_lower()
		return v == "true" or v == "1"

class Requirement:
	var cond: Cond
	var text := ""
	var toast := ""

class QuestStep:
	var id := ""
	var text := ""
	var type := "manual"
	var target := ""
	var marker := ""
	var hint := ""
	var value := 0.0
	var requires: Array[Requirement] = []
	var on_complete: Array[Effect] = []

class QuestEvent:
	var id := ""
	var at := 0.0
	var effects: Array[Effect] = []

class QuestDef:
	var id := ""
	var title := ""
	var summary := ""
	var place := ""
	var decision := ""
	var type := BS.QuestType.MAIN
	var faction := BS.Faction.NONE
	var act := 1
	var night_min := 1
	var night_max := 20
	var district := BS.District.ALTSTADT
	var draft := false
	var auto_start := false
	var night_minutes := 0.0
	var steps: Array[QuestStep] = []
	var events: Array[QuestEvent] = []
	var on_start: Array[Effect] = []
	var on_complete: Array[Effect] = []

class DialogOption:
	var text := ""
	var next := ""
	var tag := ""
	var conds: Array[Cond] = []
	var effects: Array[Effect] = []
	var minutes := 0.0

class DialogNode:
	var id := ""
	var speaker := ""
	var text := ""
	var options: Array[DialogOption] = []

class DialogDef:
	var id := ""
	var nodes: Array[DialogNode] = []

	## Knoten zur Kennung, sonst der erste (wie UE).
	func find(node_id: String) -> DialogNode:
		for n in nodes:
			if n.id == node_id:
				return n
		return nodes[0] if not nodes.is_empty() else null

class RumorDef:
	var id := ""
	var text := ""
	var roles: PackedStringArray = []
	var conds: Array[Cond] = []
	var effects: Array[Effect] = []

class GiftDef:
	var id := ""
	var vein := BS.Vein.SCHATTEN
	var level := 1
	var name := ""
	var desc := ""
	var cost := 0.0
	var cooldown := 0.0
	var duration := 0.0
	var range_cm := 0.0
	var passive := false
	var targeted := false

class DreamDef:
	var id := ""
	var title := ""
	var text := ""

var gifts: Array[GiftDef] = []
var quests: Array[QuestDef] = []
var dialogs: Array[DialogDef] = []
var rumors: Array[RumorDef] = []
var dreams: Array[DreamDef] = []

## Alle Daten laden. Gibt die UE-Logzeile "Spieldaten: ..." zurueck.
func load_all(dir: String = DIR) -> String:
	_load_gifts(dir + "blood_gifts.json")
	_load_quests(dir + "quests.json")
	_load_dialogs(dir + "dialogs.json")
	return "Spieldaten: %d Gaben, %d Quests, %d Dialoge, %d Bluttraeume" % [gifts.size(), quests.size(), dialogs.size(), dreams.size()]

## Gabe zur Kennung oder null.
func gift(id: String) -> GiftDef:
	for g in gifts:
		if g.id == id:
			return g
	return null

## Quest zur Kennung oder null.
func quest(id: String) -> QuestDef:
	for q in quests:
		if q.id == id:
			return q
	return null

## Dialog zur Kennung oder null.
func dialog(id: String) -> DialogDef:
	for d in dialogs:
		if d.id == id:
			return d
	return null

## Bluttraum zur Kennung oder null.
func dream(id: String) -> DreamDef:
	for d in dreams:
		if d.id == id:
			return d
	return null

# ---------------------------------------------------------------- Laden

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Daten fehlen: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error(path.get_file() + " ist fehlerhaft.")
	return {}

static func _str(o: Dictionary, k: String, def: String = "") -> String:
	var v: Variant = o.get(k)
	return v if v is String else def

static func _num(o: Dictionary, k: String, def: float = 0.0) -> float:
	var v: Variant = o.get(k)
	return float(v) if (v is float or v is int) else def

static func _bool(o: Dictionary, k: String, def: bool = false) -> bool:
	var v: Variant = o.get(k)
	return v if v is bool else def

static func _value_to_string(v: Variant) -> String:
	if v is String:
		return v
	if v is bool:
		return "true" if v else "false"
	if v is float or v is int:
		var f := float(v)
		return str(int(f)) + ".0" if f == floorf(f) and absf(f) < 1e15 else str(f)
	return ""

## Bedingung lesen (UE ParseCond).
static func parse_cond(o: Dictionary) -> Cond:
	var c := Cond.new()
	c.type = _str(o, "type")
	c.s = _str(o, "flag", _str(o, "target", _str(o, "id")))
	var v: Variant = o.get("value")
	if v is String:
		var vs: String = v
		if vs.contains(":"):
			c.f = parse_time(vs)
		elif vs.is_valid_float():
			c.f = vs.to_float()
		elif c.s.is_empty():
			c.s = vs
	else:
		c.f = _num(o, "value", 0.0)
	return c

static func _conds(o: Dictionary, field: String) -> Array[Cond]:
	var out: Array[Cond] = []
	for v: Variant in o.get(field, []):
		if v is Dictionary:
			out.append(parse_cond(v))
	return out

## Wirkungen lesen (UE ParseEffects).
static func parse_effects(o: Dictionary, field: String) -> Array[Effect]:
	var out: Array[Effect] = []
	for v: Variant in o.get(field, []):
		if not v is Dictionary:
			continue
		var e := Effect.new()
		e.op = _str(v, "op")
		for k: String in v:
			if k != "op":
				e.a[k] = _value_to_string(v[k])
		out.append(e)
	return out

func _load_gifts(path: String) -> void:
	gifts.clear()
	dreams.clear()
	var root := _read(path)
	for o: Dictionary in root.get("gifts", []):
		var g := GiftDef.new()
		g.id = _str(o, "id")
		g.vein = BS.parse_vein(_str(o, "vein"))
		g.level = int(_num(o, "level", 1))
		g.name = _str(o, "name")
		g.desc = _str(o, "desc")
		g.cost = _num(o, "cost")
		g.cooldown = _num(o, "cooldown")
		g.duration = _num(o, "duration")
		g.range_cm = _num(o, "range")
		g.passive = _bool(o, "passive")
		g.targeted = _bool(o, "targeted")
		gifts.append(g)
	for o: Dictionary in root.get("dreams", []):
		var d := DreamDef.new()
		d.id = _str(o, "id")
		d.title = _str(o, "title")
		d.text = _str(o, "text")
		dreams.append(d)

func _load_quests(path: String) -> void:
	quests.clear()
	var root := _read(path)
	for o: Variant in root.get("quests", []):
		if not o is Dictionary:
			continue
		var q := QuestDef.new()
		q.id = _str(o, "id")
		q.title = _str(o, "title")
		q.summary = _str(o, "summary")
		q.place = _str(o, "place")
		q.decision = _str(o, "decision")
		var t := _str(o, "type", "main")
		q.type = BS.QuestType.FACTION if t == "faction" else (BS.QuestType.SIDE if t == "side" else BS.QuestType.MAIN)
		q.faction = BS.parse_faction(_str(o, "faction"))
		q.act = int(_num(o, "act", 1))
		var nights: Variant = o.get("nights")
		if nights is Array and nights.size() >= 2:
			q.night_min = int(nights[0])
			q.night_max = int(nights[1])
		q.district = BS.parse_district(_str(o, "district", "altstadt"))
		q.draft = _bool(o, "draft")
		q.auto_start = _bool(o, "autostart")
		q.night_minutes = _num(o, "night_minutes")
		q.on_start = parse_effects(o, "on_start")
		q.on_complete = parse_effects(o, "on_complete")
		for ev: Variant in o.get("events", []):
			if not ev is Dictionary:
				continue
			var e := QuestEvent.new()
			e.id = _str(ev, "id")
			e.at = parse_time(_str(ev, "at", "17:00"))
			e.effects = parse_effects(ev, "effects")
			q.events.append(e)
		for sv: Variant in o.get("steps", []):
			if not sv is Dictionary:
				continue
			var s := QuestStep.new()
			s.id = _str(sv, "id")
			s.text = _str(sv, "text")
			s.type = _str(sv, "type", "manual")
			s.target = _str(sv, "target")
			s.marker = _str(sv, "marker")
			s.hint = _str(sv, "hint")
			var val: Variant = sv.get("value")
			if val is String:
				s.value = parse_time(val) if String(val).contains(":") else String(val).to_float()
			else:
				s.value = _num(sv, "value")
			for rv: Variant in sv.get("requires", []):
				if not rv is Dictionary:
					continue
				var r := Requirement.new()
				r.cond = parse_cond(rv)
				r.text = _str(rv, "text")
				r.toast = _str(rv, "toast")
				s.requires.append(r)
			s.on_complete = parse_effects(sv, "on_complete")
			q.steps.append(s)
		quests.append(q)

func _load_dialogs(path: String) -> void:
	dialogs.clear()
	rumors.clear()
	var root := _read(path)
	for o: Variant in root.get("rumors", []):
		if not o is Dictionary:
			continue
		var r := RumorDef.new()
		r.id = _str(o, "id")
		r.text = _str(o, "text")
		for role: Variant in o.get("roles", []):
			r.roles.append(String(role))
		r.conds = _conds(o, "conds")
		r.effects = parse_effects(o, "effects")
		rumors.append(r)
	for o: Variant in root.get("dialogs", []):
		if not o is Dictionary:
			continue
		var d := DialogDef.new()
		d.id = _str(o, "id")
		for nv: Variant in o.get("nodes", []):
			if not nv is Dictionary:
				continue
			var n := DialogNode.new()
			n.id = _str(nv, "id")
			n.speaker = _str(nv, "speaker")
			n.text = _str(nv, "text")
			for ov: Variant in nv.get("options", []):
				if not ov is Dictionary:
					continue
				var op := DialogOption.new()
				op.text = _str(ov, "text")
				op.next = _str(ov, "next")
				op.tag = _str(ov, "tag")
				op.minutes = _num(ov, "minutes")
				op.conds = _conds(ov, "conds")
				op.effects = parse_effects(ov, "effects")
				n.options.append(op)
			d.nodes.append(n)
		dialogs.append(d)

# ---------------------------------------------------------------- Texte

## Name der Ader.
static func vein_name(v: BS.Vein) -> String:
	return ["Schatten", "Wille", "Fleisch", "Erbe"][v] if v < BS.Vein.MAX else "?"

## Anzeigename der Blutnote.
static func note_name(n: BS.Note) -> String:
	return ["", "ANGST", "EUPHORIE", "WUT", "TRAUER", "RAUSCH"][n]

## Wirkung der Blutnote.
static func note_effect(n: BS.Note) -> String:
	return ["", "Tempo, Schatten-Gaben kosten die Hälfte", "Charisma, Zeugen bemerken dich schwerer",
		"Stärke, Treffer kosten halb so viel", "Willenskraft, Hunger steigt langsamer",
		"zufälliger Effekt, höheres Raserei-Risiko"][n]

## Farbe der Blutnote (linear, wie UE).
static func note_color(n: BS.Note) -> Color:
	match n:
		BS.Note.ANGST:
			return Color(0.35, 0.62, 1.0)
		BS.Note.EUPHORIE:
			return Color(1.0, 0.82, 0.18)
		BS.Note.WUT:
			return Color(1.0, 0.12, 0.08)
		BS.Note.TRAUER:
			return Color(0.55, 0.45, 1.0)
		BS.Note.RAUSCH:
			return Color(0.3, 1.0, 0.45)
	return Color(0.7, 0.1, 0.12)

## Name der Fraktion.
## Name des Bezirks (UE BSLayoutUtil::DistrictName).
static func district_name(d: BS.District) -> String:
	return ["Ernst-August-Stadt & Bahnhof", "Calenberger Neustadt", "Altstadt", "Glocksee & Linden", "Masch & Unterstadt", "Herrenhausen & Großer Garten", "?"][clampi(d, 0, 6)]

static func faction_name(f: BS.Faction) -> String:
	return ["—", "Neustädter Hof", "Rat der Altstadt", "Die Ertrunkenen", "Die Lichtwache"][f]

## Name der Fähigkeit eines Gebundenen.
static func skill_name(s: BS.BoundSkill) -> String:
	return ["Wundarzt", "Setzerin", "Kutscher", "Polizeidiener"][s]

## Name der Aufgabe eines Gebundenen.
static func task_name(t: BS.BoundTask) -> String:
	return ["Ruhen", "Informationen sammeln", "Einkaufen (Aderlassblut)", "Sabotage", "Meldungen aus der Zeitung halten"][t]

## Name der Schuldgröße.
static func debt_size_name(s: BS.DebtSize) -> String:
	return ["Kleine Schuld", "Große Schuld", "Lebensschuld"][s]

## Name der Prägung.
static func imprint_name(i: BS.Imprint) -> String:
	return ["Helfer", "Zyniker", "Überlebender"][i]

## Beschreibung der Prägung.
static func imprint_desc(i: BS.Imprint) -> String:
	match i:
		BS.Imprint.ZYNIKER:
			return "Menschlichkeit 6 · Bonus-Gabe: Bezaubern. Du hast zu viele Hinterhöfe ausgeleuchtet, um noch an Gute zu glauben."
		BS.Imprint.UEBERLEBENDER:
			return "Menschlichkeit 7 · Bonus-Gabe: Klauen. Aus der Glocksee kommt nur raus, wer zäher ist als der Winter."
	return "Menschlichkeit 8 · Bonus-Gabe: Regeneration. Du hast der Stadt jeden Abend Licht gebracht. Jetzt brauchst du die Dunkelheit."

## Name der Hungerstufe.
static func hunger_name(stage: int) -> String:
	return ["SATT", "UNRUHIG", "HUNGRIG", "AUSGEHUNGERT", "RASEREI"][clampi(stage, 0, 4)]

## Wirkung der Hungerstufe.
static func hunger_effect(stage: int) -> String:
	return ["menschliche Maske möglich", "schärfere Sinne, ungeduldig", "+15 % Schaden, Menschen werden nervös",
		"+30 % Schaden, Rotsicht, die Bestie flüstert", "Kontrollverlust"][clampi(stage, 0, 4)]

## "03:00" -> Spielminute. Zeiten vor 12 Uhr zaehlen zur Folgenacht (27*60).
static func parse_time(s: String) -> float:
	var parts := s.split(":", true, 1)
	if parts.size() < 2:
		return s.to_float()
	var h := parts[0].to_float()
	var m := parts[1].to_float()
	if h < 12.0:
		h += 24.0
	return h * 60.0 + m

## Spielminute -> "HH:MM".
static func format_time(game_minute: float) -> String:
	var mi := floori(game_minute)
	return "%02d:%02d" % [floori(mi / 60.0) % 24, mi % 60]
