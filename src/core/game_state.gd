class_name GameState
extends Node
## Haelt den Kampagnenstand ueber alle Naechte und speichert ihn (Port von UE BSGameInstance).
## Laeuft als Autoload "Game"; Tests erzeugen eigene Instanzen mit GameState.new().
##
## Beispiel:
##     var g := GameState.new()
##     g.new_campaign(BS.Imprint.HELFER, 0)
##     g.add_schleier(BS.District.ALTSTADT, 5.0)

const SAVE_DIR := "user://saves/"
const DEFAULT_SLOT := "Blutschuld1843"
const SAVE_VERSION := 1

var campaign := CampaignData.new()
## Stand zu Beginn der Nacht (fuer "Nacht neu beginnen").
var night_start := CampaignData.new()
var data := GameData.new()
## Wurde gerade ein Spielstand geladen (Intro ueberspringen)?
var resume_from_save := false

func _init() -> void:
	var line := data.load_all()
	print(line)
	new_campaign(BS.Imprint.HELFER, 0)
	campaign.character_created = false
	night_start = campaign.copy()

# ---------------------------------------------------------------- Kampagne

## Die beiden festen Protagonisten: 0 = Johanne Albers, 1 = Jakob Albers.
static func protagonist_name(preset: int) -> String:
	return "Jakob Albers" if preset == 1 else "Johanne Albers"

## Neue Kampagne (UE NewCampaign). Nachtdauer, Kamera und Wegweiser bleiben erhalten.
func new_campaign(imprint: BS.Imprint, appearance: int) -> void:
	var keep_minutes := campaign.night_real_minutes if campaign.night_real_minutes > 0.0 else BSSettings.num("default_night_real_minutes", 20.0)
	var keep_cam := campaign.camera_mode
	var keep_way := campaign.waypoint_mode
	var d := CampaignData.new()
	d.appearance_preset = 1 if appearance == 1 else 0
	d.player_name = protagonist_name(d.appearance_preset)
	d.imprint = imprint
	d.character_created = true
	d.night_real_minutes = keep_minutes
	d.camera_mode = keep_cam
	d.waypoint_mode = keep_way
	d.humanity = 8.0 if imprint == BS.Imprint.HELFER else (6.0 if imprint == BS.Imprint.ZYNIKER else 7.0)
	d.blood = 46.0
	d.health = 100.0
	d.vein_levels.assign([2, 0, 0, 0])
	d.bonus_gifts.assign(["regeneration" if imprint == BS.Imprint.HELFER else ("bezaubern" if imprint == BS.Imprint.ZYNIKER else "klauen")])
	d.equipped_gifts.assign(["", "", "", ""])
	d.weapons.assign(["faeuste"])
	d.weapon = "faeuste"
	var sch: Array[float] = []
	sch.resize(BS.District.MAX)
	sch.fill(0.0)
	d.schleier = sch
	d.district = BS.District.ALTSTADT
	# Unterschluepfe laut Konzept - jeweils an Fraktionstreue gekoppelt
	_shelter(d, "shelter_gruft", "Gruft der Nikolaikapelle", BS.District.ALTSTADT, true, BS.Faction.NONE)
	_shelter(d, "shelter_haller", "Dr. Hallers Keller (Osterstraße)", BS.District.ALTSTADT, true, BS.Faction.NONE)
	_shelter(d, "shelter_schenke", "Keller unter der Broyhan-Schenke", BS.District.ALTSTADT, false, BS.Faction.RAT)
	_shelter(d, "shelter_schloss", "Kammer im Leineschloss", BS.District.ALTSTADT, false, BS.Faction.HOF)
	_shelter(d, "shelter_muehle", "Mühlenkeller der Ertrunkenen", BS.District.MASCH, false, BS.Faction.ERTRUNKENE)
	d.current_shelter = "shelter_gruft"
	for r: Array in [["Mira", false], ["Fiete Ahlers", true], ["Amalie von Rautenfels", true], ["Dr. Friedrich Haller", false],
			["Hinrich Ohlendorf", false], ["Graf von Wedelstein", false], ["Magdalena Kroll", false], ["Hanna Wehrle", false]]:
		var rel := CampaignData.Relation.new()
		rel.name = r[0]
		rel.romanceable = r[1]
		d.relations.append(rel)
	campaign = d
	auto_equip()

static func _shelter(d: CampaignData, id: String, n: String, di: BS.District, unlocked: bool, f: BS.Faction) -> void:
	var s := CampaignData.Shelter.new()
	s.id = id
	s.name = n
	s.district = di
	s.unlocked = unlocked
	s.blackout = true
	s.faction = f
	d.shelters.append(s)

## Stand zu Nachtbeginn merken.
func snapshot_night_start() -> void:
	night_start = campaign.copy()

## Nacht neu beginnen.
func restore_night_start() -> void:
	campaign = night_start.copy()

## Spielstand als JSON in user://saves/ schreiben (erst .tmp, dann umbenennen).
func save_game(slot: String = DEFAULT_SLOT) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := SAVE_DIR + slot + ".json"
	var doc := {"version": SAVE_VERSION, "saved_at": Time.get_datetime_string_from_system(false, true), "data": campaign.to_dict()}
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

## Spielstand laden und alte Staende angleichen (UE LoadGame).
func load_game(slot: String = DEFAULT_SLOT) -> bool:
	var path := SAVE_DIR + slot + ".json"
	if not FileAccess.file_exists(path):
		return false
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not doc is Dictionary or not (doc as Dictionary).get("data") is Dictionary:
		return false
	var c := CampaignData.new()
	c.from_dict(doc["data"])
	while c.schleier.size() < BS.District.MAX:
		c.schleier.append(0.0)
	while c.vein_levels.size() < 4:
		c.vein_levels.append(0)
	while c.equipped_gifts.size() < 4:
		c.equipped_gifts.append("")
	if not c.weapons.has("faeuste"):
		c.weapons.insert(0, "faeuste")
	if not c.weapons.has(c.weapon):
		c.weapon = "faeuste"
	c.appearance_preset = clampi(c.appearance_preset, 0, 1)
	c.player_name = protagonist_name(c.appearance_preset)
	campaign = c
	night_start = campaign.copy()
	resume_from_save = true
	return true

## Gibt es einen Spielstand?
func has_save(slot: String = DEFAULT_SLOT) -> bool:
	return FileAccess.file_exists(SAVE_DIR + slot + ".json")

# ---------------------------------------------------------------- Flags und Variablen

## Ist das Flag gesetzt?
func has_flag(f: String) -> bool:
	return campaign.flags.has(f)

## Flag setzen.
func set_flag(f: String) -> void:
	if not campaign.flags.has(f):
		campaign.flags.append(f)

## Flag loeschen.
func clear_flag(f: String) -> void:
	campaign.flags.erase(f)

## Kampagnenvariable (0, wenn unbekannt).
func get_var(k: String) -> float:
	return float(campaign.vars.get(k, 0.0))

## Kampagnenvariable setzen.
func set_var(k: String, v: float) -> void:
	campaign.vars[k] = v

## Kampagnenvariable erhoehen.
func add_var(k: String, v: float) -> void:
	campaign.vars[k] = get_var(k) + v

# ---------------------------------------------------------------- Werte

## Hungerstufe 0 (satt) bis 4 (Raserei) aus dem Blut (UE HungerStage).
func hunger_stage() -> int:
	var b := campaign.blood
	var rage := 15.0
	var h := humanity_int()
	if h <= 3:
		rage = 25.0
	elif h >= 8:
		rage = 10.0
	if campaign.note_effect == BS.Note.RAUSCH:
		rage += 10.0
	if campaign.note_effect == BS.Note.TRAUER:
		rage -= 5.0
	if b < rage:
		return 4
	if b < 40.0:
		return 3
	if b < 60.0:
		return 2
	if b < 80.0:
		return 1
	return 0

## Menschlichkeit als ganze Stufe 0..10.
func humanity_int() -> int:
	return clampi(floori(campaign.humanity + 0.001), 0, 10)

## Menschlichkeit aendern (0..10).
func add_humanity(delta: float) -> void:
	campaign.humanity = clampf(campaign.humanity + delta, 0.0, 10.0)

## Schleier des Bezirks.
func get_schleier(d: BS.District) -> float:
	return campaign.schleier[d] if d < campaign.schleier.size() else 0.0

## Schleier des Bezirks aendern (0..100), merkt den Hoechstwert.
func add_schleier(d: BS.District, delta: float) -> void:
	while campaign.schleier.size() < BS.District.MAX:
		campaign.schleier.append(0.0)
	if d >= campaign.schleier.size():
		return
	campaign.schleier[d] = clampf(campaign.schleier[d] + delta, 0.0, 100.0)
	campaign.max_schleier = maxf(campaign.max_schleier, campaign.schleier[d])

## Schleier im aktuellen Bezirk.
func current_schleier() -> float:
	return get_schleier(campaign.district as BS.District)

## Blutpotenz gutschreiben; ganze Punkte werden zu Aufstiegspunkten.
func add_potency(amount: float) -> void:
	var before := campaign.potency_total
	campaign.potency_total += amount
	campaign.potency_points += floori(campaign.potency_total) - floori(before)

# ---------------------------------------------------------------- Gaben

## Stufe der Ader.
func vein_level(v: BS.Vein) -> int:
	return campaign.vein_levels[v] if v < campaign.vein_levels.size() else 0

## Warum eine Gabe gesperrt ist ("" = frei).
func gift_lock_reason(g: GameData.GiftDef) -> String:
	if humanity_int() >= 8 and g.level >= 5 and (g.vein == BS.Vein.FLEISCH or g.vein == BS.Vein.WILLE):
		return "gesperrt: Menschlichkeit 8+"
	if g.vein == BS.Vein.ERBE and not has_flag("erbe_offen"):
		return "gesperrt: Erbe-Ader noch verschlossen (Akt II)"
	return ""

## Ist die Gabe gesperrt (Menschlichkeit, Erbe)?
func is_gift_locked(g: GameData.GiftDef) -> bool:
	return gift_lock_reason(g) != ""

## Ist die Gabe nutzbar (Aderstufe oder Bonus, nicht gesperrt)?
func is_gift_unlocked(id: String) -> bool:
	var g := data.gift(id)
	if g == null or is_gift_locked(g):
		return false
	return campaign.bonus_gifts.has(id) or vein_level(g.vein) >= g.level

## Warum die Ader nicht steigen kann ("" = sie kann).
func raise_vein_reason(v: BS.Vein) -> String:
	var l := vein_level(v)
	if l >= 5:
		return "höchste Stufe"
	if v == BS.Vein.ERBE and not has_flag("erbe_offen"):
		return "Erbe-Ader verschlossen"
	if campaign.potency_points < l + 1:
		return "braucht %d Blutpotenz" % (l + 1)
	return ""

## Ader um eine Stufe heben (kostet Stufe+1 Potenz).
func raise_vein(v: BS.Vein) -> bool:
	if raise_vein_reason(v) != "":
		return false
	campaign.potency_points -= campaign.vein_levels[v] + 1
	campaign.vein_levels[v] += 1
	auto_equip()
	return true

## Freie Schnelltasten-Plaetze mit nutzbaren aktiven Gaben fuellen.
func auto_equip() -> void:
	campaign.equipped_gifts.resize(4)
	for g in data.gifts:
		if g.passive or g.id == "schattenschritt" or not is_gift_unlocked(g.id) or campaign.equipped_gifts.has(g.id):
			continue
		for i in 4:
			if campaign.equipped_gifts[i].is_empty():
				campaign.equipped_gifts[i] = g.id
				break

# ---------------------------------------------------------------- Schuldbuch

## Neue Schuld eintragen.
func add_debt(party: String, faction: BS.Faction, size: BS.DebtSize, i_owe: bool, reason: String, demand: String = "") -> CampaignData.Debt:
	var d := CampaignData.Debt.new()
	d.id = "schuld_%d_%d" % [campaign.night, campaign.debts.size()]
	d.party = party
	d.faction = faction
	d.size = size
	d.i_owe = i_owe
	d.reason = reason
	d.demand = demand
	d.night = campaign.night
	campaign.debts.append(d)
	return d

## Schuld begleichen (+1 Zuneigung).
func settle_debt(index: int) -> bool:
	if index < 0 or index >= campaign.debts.size() or campaign.debts[index].settled:
		return false
	campaign.debts[index].settled = true
	relation(campaign.debts[index].party).affinity += 1.0
	return true

## Schuld verweigern (-3 Zuneigung, Feindschaft).
func refuse_debt(index: int) -> bool:
	if index < 0 or index >= campaign.debts.size() or campaign.debts[index].settled:
		return false
	var d := campaign.debts[index]
	d.refused = true
	d.settled = true
	var r := relation(d.party)
	r.affinity -= 3.0
	r.hostile = true
	return true

## Forderung an eine andere Partei verkaufen (eine Stufe kleiner).
func trade_debt(index: int, new_party: String, new_faction: BS.Faction) -> bool:
	if index < 0 or index >= campaign.debts.size():
		return false
	var old := campaign.debts[index]
	if old.i_owe or old.settled:
		return false
	old.settled = true
	var new_size := BS.DebtSize.GROSS if old.size == BS.DebtSize.LEBEN else BS.DebtSize.KLEIN
	add_debt(new_party, new_faction, new_size, false, "Gekauft: Forderung gegen %s" % old.party)
	return true

## Offene Schulden (eigene oder fremde).
func open_debts(i_owe: bool) -> int:
	var n := 0
	for d in campaign.debts:
		if not d.settled and d.i_owe == i_owe:
			n += 1
	return n

# ---------------------------------------------------------------- Gebundene, Beziehungen

## Gebundenen aufnehmen (hoechstens drei). Ohne Einwilligung kostet es Menschlichkeit.
func add_bound(n: String, skill: BS.BoundSkill, consent: bool) -> bool:
	if campaign.bound.size() >= 3:
		return false
	for b in campaign.bound:
		if b.name == n:
			return false
	var b := CampaignData.Bound.new()
	b.name = n
	b.skill = skill
	b.consent = consent
	b.loyalty = 60.0 if consent else 40.0
	b.dependency = 20.0
	campaign.bound.append(b)
	if not consent:
		add_humanity(-1.0)
	return true

## Hat ein Gebundener diese Faehigkeit?
func has_bound_skill(s: BS.BoundSkill) -> bool:
	for b in campaign.bound:
		if b.skill == s:
			return true
	return false

## Beziehung zur Figur (wird angelegt, falls neu).
func relation(n: String) -> CampaignData.Relation:
	for r in campaign.relations:
		if r.name == n:
			return r
	var r := CampaignData.Relation.new()
	r.name = n
	campaign.relations.append(r)
	return r

## Von einem Vampir getrunken; dreimal = Blutbund.
func register_blood_drink(vampire_name: String) -> void:
	var r := relation(vampire_name)
	r.blood_drinks += 1
	if r.blood_drinks >= 3:
		r.blood_bond = true

## Queststand (wird angelegt, falls neu).
func quest_state(id: String) -> CampaignData.QuestState:
	for q in campaign.quests:
		if q.id == id:
			return q
	var q := CampaignData.QuestState.new()
	q.id = id
	campaign.quests.append(q)
	return q

## Status der Quest.
func quest_status(id: String) -> BS.QuestStatus:
	for q in campaign.quests:
		if q.id == id:
			return q.status as BS.QuestStatus
	return BS.QuestStatus.INACTIVE

## Unterschlupf zur Kennung oder null.
func shelter(id: String) -> CampaignData.Shelter:
	for s in campaign.shelters:
		if s.id == id:
			return s
	return null
