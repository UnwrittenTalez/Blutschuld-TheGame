class_name NightDirector
extends Node
## Spielschleife einer Nacht (Port von UE Core/BSNightDirector): Uhrzeit, Hunger, Raserei, Enden,
## Tagphase, Bevoelkerung, Streifen und Polizeikommando, Kuss und Biss, Blutspuren, Quests mit
## Ereignissen und Schritten, Bedingungen und Wirkungen, Dialoge, Geruechte, Innenraeume und
## Durchgaenge, Ziele mit Wegpunkt, Banner, Meldungen, Zeugen, Licht und Fraktionsgroll.
## Laeuft als Autoload "Director"; Tests erzeugen eigene Instanzen und setzen game, layout, player.
##
## Beispiel:
##     var d := NightDirector.new()
##     d.game = GameState.new(); d.layout = AltstadtLayout.make(); d.world_root = szene
##     d.start_night()
##     d.apply_effect(GameData.Effect ...)   # wie aus quests.json

## Meldung am Bildschirmrand (HUD).
signal toast_shown(text: String, color: Color, seconds: float)
## Schwebender Text an einer Weltposition (HUD).
signal float_text_shown(world_pos: Vector3, text: String, color: Color, seconds: float)
## Satz einer Figur (Sprechblase im HUD).
signal speech_shown(who: Node3D, text: String, color: Color, seconds: float)
## Spielende der Nacht.
signal night_ended(ending: BS.Ending)
## Raum betreten oder verlassen ("" = draussen).
signal room_changed(room_id: String)

## Art eines Bedienpunkts (UE EBSInteractKind).
enum IKind { MARKER, DOOR, SHELTER, TRAVEL, PICKUP, LORE, VALVE, FIRE, BIN }
## Art des Trinkens (UE EBSFeedMethod).
enum Feed { AMBUSH, SEDUCTION, HERD, REMOTE, FINISHER, RAT, DIABLERIE }

const COL_SOFT := Color(0.9, 0.88, 0.85)
const COL_RED := Color(1.0, 0.35, 0.3)
const COL_GOLD := Color(1.0, 0.82, 0.45)
const COL_BLOOD := Color(0.85, 0.08, 0.1)
const FREE_NIGHT := "› Freie Nacht: jagen, ermitteln, Laternen löschen, den Schleier niedrig halten. Vor 06:30 in einen Unterschlupf."

## Bedienpunkt der Welt (UE ABSInteractable): Tuer, Unterschlupf, Fundstueck, Blutspur, Gasschieber ...
class Interactable:
	extends RefCounted
	var kind: int = IKind.MARKER
	var id := ""
	var label := ""
	var text := ""
	var p := Vector2.ZERO
	var radius := 180.0
	var used := false
	var open := false
	var hidden_bodies := 0
	var closed_at := -1.0

	## Liegt pos (Grundriss) im Radius?
	func in_range(pos: Vector2) -> bool:
		return pos.distance_to(p) <= radius

var phase: BS.Phase = BS.Phase.PLAY
var ending: BS.Ending = BS.Ending.NONE
var end_title := ""
var end_text := ""
## Spielminute (17:04 = 1024, 06:30 = 1830).
var game_minute := 1024.0
## Spielminuten je Sekunde.
var time_scale := 0.67
var main_quest_id := ""
var current_room := ""
var warning := ""
var day_dream := ""
var day_report: Array[String] = []
## Raserei aktiv.
var rage := false
var rage_k := 0.0
var sight := false
var sight_k := 0.0
## Kamera-Erschuetterung 0..1, klingt ab.
var shake_amt := 0.0
var burn_amt := 0.0
var flash_amt := 0.0
var fade_amt := 0.0
var dark_amt := 0.0
var portal_fade := 0.0
var player: PlayerCharacter
var npcs: Array[NPC] = []
var layout: WorldLayout:
	set(v):
		layout = v
		_build_graph()
var game: GameState
## Knoten, unter dem Figuren erscheinen (Szene der Stadt).
var world_root: Node3D
var interactables: Array[Interactable] = []
## Stadtleben der laufenden Nacht (null ohne Welt).
var city_life: CityLife
## Partikel und Zerbrechliches der laufenden Nacht (null ohne Welt).
var particles: Particles
var breakables: Breakables
## Bodenhoehe (cm) an einem Grundriss-Punkt, von der Welt geliefert.
var ground_z := Callable()
## Schornsteinmuendungen (UE-cm) aus der Welt.
var chimneys: Array[Vector3] = []
## Geloeschte Laternen (Index in layout.lamps).
var lamp_out := PackedByteArray()
# --- Kuss ---
var kiss_target: NPC
var kiss_method: int = Feed.AMBUSH
var kiss_p := 0.0
var kiss_speed := 0.34
var kiss_violent := false
var feeds_this_night := 0
var lore_this_night := 0
# --- Dialog ---
var active_dialog: GameData.DialogDef
var dialog_node := ""
var talk_partner: NPC
var rumor_text := ""
# --- Banner ---
var banner_title := ""
var banner_sub := ""
var banner_t := 0.0
var banner_l := 0.0
var banner_queue: Array[Dictionary] = []
## Saetze der Figuren: {"who", "text", "color", "t", "l"}.
var speech: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()

var fired_events_this_night: Array[String] = []
var _patrols_out := false
var _task_force_out := false
var _task_force_debt := false
var _warn5 := false
var _warn6 := false
var _warn630 := false
var _dark_reported := false
var _early_risers := false
var _routine_t := 0.0
var _blood_bag_t := 0.0
var _gulp_t := 0.0
var _last_hour := -1
var _loaded_district := -1
var _grudge_until: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _toast_until: Dictionary = {}
var _clock := 0.0
var _drop_n := 0
var _astar := AStar2D.new()
var _player_light := 0.0
var _player_light_frame := -1

var _hit_stop_left := 0.0
var _hit_stop_scale := 1.0
var _slow_left := 0.0
var _slow_scale := 1.0
var _last_usec := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_usec = Time.get_ticks_usec()
	if game == null:
		game = get_node_or_null("/root/Game") as GameState

# ---------------------------------------------------------------- Einstellungen

static func _s(key: String, def: float) -> float:
	return BSSettings.num(key, def)

func _data() -> GameData:
	return game.data if game != null else null

func _paused() -> bool:
	return is_inside_tree() and get_tree().paused

func _set_paused(on: bool) -> void:
	if is_inside_tree():
		get_tree().paused = on

# ---------------------------------------------------------------- Rueckmeldungen

## Meldung anzeigen (gleiche Meldung waehrend sie sichtbar ist nur einmal).
func toast(text: String, color: Color = COL_SOFT, seconds: float = 3.0) -> void:
	var t := personalize(text)
	if float(_toast_until.get(t, -1.0)) > _clock:
		return
	_toast_until[t] = _clock + seconds * 0.5
	toast_shown.emit(t, color, seconds)

## Schwebenden Text an einer Weltposition anzeigen.
func float_text(world_pos: Vector3, text: String, color: Color = Color.WHITE, seconds: float = 1.0) -> void:
	float_text_shown.emit(world_pos, text, color, seconds)

## Satz einer Figur (Sprechblase).
func say(who: Node3D, text: String, seconds: float = 3.0, color: Color = COL_SOFT) -> void:
	if who == null or text.is_empty():
		return
	for i in range(speech.size() - 1, -1, -1):
		if speech[i].who == who:
			speech.remove_at(i)
	speech.append({"who": who, "text": text, "color": color, "t": 0.0, "l": seconds})
	if speech.size() > 12:
		speech.remove_at(0)
	speech_shown.emit(who, text, color, seconds)

## Grosse Zeile in der Bildmitte; laeuft schon eine, wird eingereiht (first: diese zuerst).
func banner(title: String, sub: String, seconds: float, first: bool = false) -> void:
	if banner_t < banner_l and not banner_title.is_empty():
		if not first:
			banner_queue.append({"title": title, "sub": sub, "l": seconds})
			return
		banner_queue.insert(0, {"title": banner_title, "sub": banner_sub, "l": banner_l})
	banner_title = personalize(title)
	banner_sub = personalize(sub)
	banner_t = 0.0
	banner_l = seconds

## Platzhalter ersetzen: {name}, {vorname}, {npc}, {absicht}, {geruecht}, {anzuender}.
func personalize(s: String) -> String:
	if not s.contains("{"):
		return s
	var male := game != null and game.campaign.appearance_preset == 1
	var r := s.replace("{name}", GameState.protagonist_name(1 if male else 0))
	r = r.replace("{vorname}", "Jakob" if male else "Johanne")
	var tp := talk_partner if is_instance_valid(talk_partner) else null
	r = r.replace("{npc}", tp.npc_name if tp != null else "Fremder")
	r = r.replace("{absicht}", tp.intent if (tp != null and tp.intent != "") else "Das geht dich nichts an.")
	r = r.replace("{geruecht}", rumor_text)
	r = r.replace("{anzuender}", "Laternenanzünder" if male else "Laternenanzünderin")
	return r

## Notiz ins Journal (einmalig).
func add_note(text: String) -> void:
	if game == null or text.is_empty() or game.campaign.notes.has(text):
		return
	game.campaign.notes.append(text)
	toast("Notiz im Journal [Tab]", COL_GOLD, 2.5)

# ---------------------------------------------------------------- Schleier, Zeugen, Licht

## Schleier im aktuellen Bezirk aendern; unter Gaslaternen doppelt (UE AddSchleier).
func add_schleier(amount: float, reason: String = "") -> void:
	if game == null:
		return
	var lantern := false
	if amount > 0.0 and player != null and player.laternenloescher_t <= 0.0 and gas_light_at(player.pos2d()) > 0.2:
		amount *= _s("lantern_schleier_multiplier", 2.0)
		lantern = true
	game.add_schleier(game.campaign.district as BS.District, amount)
	if reason != "":
		toast("%s (Schleier %+d%s)" % [reason, roundi(amount), " · unter der Gaslaterne" if lantern else ""], COL_RED if amount > 0.0 else COL_SOFT)

## Wird die Tat bei pos gesehen? Zeugen werden alarmiert (UE Witnessed).
func witnessed(pos: Vector3, except: NPC, violent: bool) -> bool:
	if game == null or layout == null:
		return false
	var r := _s("witness_radius", 2200.0)
	if game.campaign.note_effect == BS.Note.EUPHORIE:
		r *= 0.55
	if game.hunger_stage() >= 2:
		r *= 1.15
	if game.hunger_stage() == 0 and not violent:
		r *= 0.8
	var p2 := BSCharacter.to_2d(pos)
	var light := light_at_2d(p2)
	var any := false
	for n in npcs:
		if n == except or not is_instance_valid(n) or not n.can_witness():
			continue
		var d := n.pos2d().distance_to(p2)
		if d > r:
			continue
		if light < 0.25 and d > _s("witness_dark_radius", 900.0):
			continue
		if not layout.los(n.pos2d(), p2):
			continue
		any = true
		n.alert(pos)
	return any

## Alle Zeugen im Umkreis alarmieren (Horn, Schrei).
func alarm(pos: Vector3, radius: float, except: NPC = null) -> void:
	var p2 := BSCharacter.to_2d(pos)
	for n in npcs:
		if n != except and is_instance_valid(n) and n.can_witness() and n.pos2d().distance_to(p2) < radius:
			n.alert(pos)

## Fraktion jagt die Spielfigur fuer seconds (Treffer an einem Gebundenen).
func add_faction_grudge(f: BS.Faction, seconds: float = 120.0) -> void:
	var i := int(f)
	if i <= 0 or i >= _grudge_until.size():
		return
	var fresh := not has_faction_grudge(f)
	_grudge_until[i] = maxf(_grudge_until[i], _clock + seconds)
	if fresh:
		toast("Die Lakaien des Hofs haben dich gezeichnet." if f == BS.Faction.HOF else "Die Gebundenen des Rats jagen dich jetzt.", Color(1.0, 0.4, 0.3), 3.0)

## Hat die Fraktion gerade Groll?
func has_faction_grudge(f: BS.Faction) -> bool:
	var i := int(f)
	return i > 0 and i < _grudge_until.size() and _grudge_until[i] > _clock

## Groll aufheben (Selbsttest).
func clear_faction_grudge(f: BS.Faction) -> void:
	if int(f) > 0 and int(f) < _grudge_until.size():
		_grudge_until[int(f)] = 0.0

## Brennt die Laterne i?
func lamp_lit(i: int) -> bool:
	if layout == null or i < 0 or i >= layout.lamps.size():
		return false
	var lp: Dictionary = layout.lamps[i]
	if bool(lp.get("broken", false)) or (i < lamp_out.size() and lamp_out[i] != 0):
		return false
	var v := String(lp.get("valve", ""))
	return v == "" or game == null or not game.campaign.closed_valves.has(v)

## Gaslicht der Laternen an p (0..1).
func gas_light_at(p: Vector2) -> float:
	if layout == null:
		return 0.0
	var rad := _s("lamp_light_radius", 1500.0)
	var l := 0.0
	for i in layout.lamps.size():
		var d := p.distance_to(layout.lamps[i].p)
		if d < rad and lamp_lit(i):
			l = maxf(l, 1.0 - d / rad)
	return l

## Helligkeit an p (0..1): Laternen, Lichtzonen, Kohlenbecken (UE ABSWorldBuilder::LightAt).
func light_at_2d(p: Vector2) -> float:
	if layout == null:
		return 0.0
	var l := gas_light_at(p)
	for z in layout.light_zones:
		if p.distance_to(z.p) < float(z.radius):
			l = maxf(l, float(z.strength))
	for f in layout.fires:
		var d := p.distance_to(f)
		if d < 900.0:
			l = maxf(l, 0.6 * (1.0 - d / 900.0))
	return l

## Helligkeit an einer Weltposition.
func light_at(pos: Vector3) -> float:
	return light_at_2d(BSCharacter.to_2d(pos))

## Helligkeit an der Spielfigur (einmal je Bild berechnet; Wachen fragen das oft).
func player_light() -> float:
	if player == null:
		return 0.0
	var f := Engine.get_physics_frames()
	if f != _player_light_frame:
		_player_light_frame = f
		_player_light = light_at_2d(player.pos2d())
	return _player_light

## Steht die Spielfigur im Licht?
func is_player_lit() -> bool:
	return player_light() > 0.25

## Naechste lebende Figur (ohne Verbuendete).
func nearest_npc(pos: Vector3, max_dist: float, humans_only: bool = true, alive_only: bool = true, except: NPC = null) -> NPC:
	var best: NPC = null
	var best_d := max_dist
	var p2 := BSCharacter.to_2d(pos)
	for n in npcs:
		if n == except or not is_instance_valid(n):
			continue
		if alive_only and (not n.is_alive() or n.is_down()):
			continue
		if humans_only and not n.is_human():
			continue
		if n.kind == BS.NPCKind.ALLY:
			continue
		var d := n.pos2d().distance_to(p2)
		if d < best_d:
			best_d = d
			best = n
	return best

# ---------------------------------------------------------------- Wege (Ersatz fuer Recast)

func _build_graph() -> void:
	_astar.clear()
	if layout == null:
		return
	for i in layout.nodes.size():
		_astar.add_point(i, layout.nodes[i])
	for i in layout.adj.size():
		for j in layout.adj[i]:
			if j > i:
				_astar.connect_points(i, j)

## Weg von a nach b (cm) ueber das Strassennetz; endet in b.
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if layout != null and _astar.get_point_count() > 0:
		var na := layout.nearest_node(a)
		var nb := layout.nearest_node(b)
		if na >= 0 and nb >= 0 and na != nb:
			out = _astar.get_point_path(na, nb)
	out.append(b)
	return out

# ---------------------------------------------------------------- Zeitgefuehl

## Kurzer Trefferstopp: Zeit fuer seconds Echtzeit auf time_scale.
func hit_stop(seconds: float, scale: float) -> void:
	_hit_stop_left = maxf(_hit_stop_left, seconds)
	_hit_stop_scale = scale

## Zeitlupe (Parade, Konter).
func slow_mo(scale: float, seconds: float) -> void:
	_slow_scale = scale
	_slow_left = maxf(_slow_left, seconds)

## Kamera erschuettern (0..1).
func shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)

## Roter Bildblitz (Treffer).
func flash(amount: float) -> void:
	flash_amt = maxf(flash_amt, amount)

# ---------------------------------------------------------------- Ablauf der Nacht

## Nacht beginnen (UE StartNight): Quests der Nacht, Bevoelkerung, Spielfigur im Unterschlupf, Banner.
func start_night() -> void:
	if game == null:
		return
	_set_paused(false)
	var c := game.campaign
	if c.schleier.size() < BS.District.MAX:
		c.schleier.resize(BS.District.MAX)
	if not game.has_flag("wegweiser_v2"):
		c.waypoint_mode = 2
		game.set_flag("wegweiser_v2")
	if _loaded_district != c.district:
		_loaded_district = c.district
		_build_interactables()
	_clear_actors()
	game_minute = _s("night_start_minute", 1024.0)
	ending = BS.Ending.NONE
	kiss_target = null
	rage = false
	rage_k = 0.0
	flash_amt = 0.0
	fade_amt = 0.0
	dark_amt = 0.0
	burn_amt = 0.0
	_patrols_out = false
	_task_force_out = false
	_task_force_debt = false
	_warn5 = false
	_warn6 = false
	_warn630 = false
	_dark_reported = false
	_last_hour = -1
	lore_this_night = 0
	feeds_this_night = 0
	fired_events_this_night.clear()
	_toast_until.clear()
	banner_queue.clear()
	banner_l = 0.0
	_early_risers = false
	talk_partner = null
	active_dialog = null
	speech.clear()
	lamp_out.clear()
	if layout != null:
		lamp_out.resize(layout.lamps.size())
	main_quest_id = ""
	var night_minutes := c.night_real_minutes if c.night_real_minutes > 0.0 else _s("default_night_real_minutes", 20.0)
	var d := _data()
	if d != null:
		for q in d.quests:
			if q.draft or not q.auto_start or c.night < q.night_min or c.night > q.night_max:
				continue
			var st := game.quest_state(q.id)
			if st.status == BS.QuestStatus.DONE or st.status == BS.QuestStatus.FAILED:
				continue
			if st.status == BS.QuestStatus.ACTIVE:
				st.step = 0
				st.fired_events.clear()
			start_quest(q.id, true)
		for st in c.quests:
			var q := d.quest(st.id)
			if q != null and st.status == BS.QuestStatus.ACTIVE and c.night > q.night_max:
				st.status = BS.QuestStatus.FAILED
				toast("Verpasst: %s" % q.title, COL_RED, 5.0)
		for st in c.quests:
			var q := d.quest(st.id)
			if q != null and st.status == BS.QuestStatus.ACTIVE and q.type == BS.QuestType.MAIN and main_quest_id.is_empty():
				main_quest_id = q.id
				if q.night_minutes > 0.0 and c.night_real_minutes <= 0.0:
					night_minutes = q.night_minutes
	time_scale = (_s("sunrise_minute", 1830.0) - _s("night_start_minute", 1024.0)) / maxf(60.0, night_minutes * 60.0)
	spawn_population()
	# Spielfigur: im Innenraum des Unterschlupfs aufwachen, sonst neben dessen Eingang
	var start := layout.player_start if layout != null else Vector2.ZERO
	var start_yaw := layout.player_start_yaw if layout != null else 0.0
	var wake: WorldLayout.Room = null
	if layout != null:
		for rm in layout.rooms:
			if rm.shelter != "" and rm.shelter == c.current_shelter and rm.wake != Vector2.ZERO:
				wake = rm
	if wake != null:
		start = wake.wake
		start_yaw = wake.wake_yaw
	elif layout != null and c.night > 1:
		var sm := c.current_shelter
		if layout.find_marker(sm).is_empty() and sm == "shelter_haller":
			sm = "haller_door"
		var mk := layout.find_marker(sm)
		if not mk.is_empty():
			start = mk.p
			for off: Vector2 in [Vector2(-260, 0), Vector2(260, 0), Vector2(0, -260), Vector2(0, 260)]:
				if not layout.inside_solid(mk.p + off, 60.0):
					start = mk.p + off
					break
	if player != null:
		player.place_at(start, start_yaw)
		player.global_position.y = 0.2
	current_room = ""
	portal_fade = 0.0
	if c.health <= 0.0:
		c.health = 100.0
	game.snapshot_night_start()
	phase = BS.Phase.PLAY
	_apply_night_start_effects()
	Engine.time_scale = 1.0
	banner("NACHT %d" % c.night, "%d. Oktober 1843 · %s" % [mini(2 + c.night, 22), GameData.district_name(c.district as BS.District)], 4.5, true)
	_tick_room()

## Nacht vom Stand des Nachtbeginns wiederholen.
func restart_night() -> void:
	if game == null:
		return
	game.restore_night_start()
	_loaded_district = -1
	start_night()

func _apply_night_start_effects() -> void:
	for r in day_report:
		toast(r, COL_SOFT, 5.0)
	day_report.clear()
	var sh := game.shelter(game.campaign.current_shelter)
	if sh != null:
		var used := 0
		while sh.blood_stock > 0 and game.campaign.blood < 70.0 and used < 2:
			sh.blood_stock -= 1
			game.campaign.blood = minf(100.0, game.campaign.blood + 15.0)
			used += 1
		if used > 0:
			toast("Du trinkst %d Flasche(n) Aderlassblut aus deinem Vorrat." % used, COL_SOFT)

## Nacht beenden mit Ausgang (UE EndNight).
func end_night(why: BS.Ending) -> void:
	if phase == BS.Phase.END or phase == BS.Phase.DAY:
		return
	if kiss_target != null and is_instance_valid(kiss_target):
		kiss_target.end_kiss_alive()
	kiss_target = null
	phase = BS.Phase.END
	ending = why
	_set_paused(false)
	var h := game.humanity_int() if game != null else 5
	match why:
		BS.Ending.WIN:
			end_title = "DU HAST DIE NACHT ÜBERLEBT"
			if h >= 7:
				end_text = "Die Kellertür fällt ins Schloss. Kalk, Moder, eine Pferdedecke. Draußen löscht der Lampenwärter die letzten Flammen – die Runde, die einmal deine war. Du hast getrunken, aber niemanden zurückgelassen, den du nicht wiedererkennst. Noch nicht."
			elif h >= 4:
				end_text = "Die Glocken der Marktkirche schlagen sechs. Du zählst die Gesichter dieser Nacht und verlierst dich irgendwo zwischen dem dritten und dem vierten. Du lebst. Das muss heute reichen."
			else:
				end_text = "Du schläfst gut. Das ist das Schlimmste daran."
		BS.Ending.SUNRISE:
			end_title = "SONNENAUFGANG"
			end_text = "Das erste Licht kriecht über die Masch, fängt sich im Turm der Marktkirche, dann in dir. Es tut nicht lange weh. Am Morgen kehrt ein Lehrjunge die Asche zwischen die Pflastersteine."
			fade_amt = 1.0
		BS.Ending.TORPOR:
			end_title = "STARRE"
			end_text = "Dein Körper hört auf, dir zu gehorchen. Kein Herzschlag, kein Atem, nur Gedanken in kaltem Stein. Irgendwer wird dich finden. Die Frage ist, wer zuerst."
		BS.Ending.BEAST:
			end_title = "DIE BESTIE"
			end_text = "Was von dir übrig ist, hat keinen Namen mehr. Nur Hunger. Die Stadt wird lernen, dass es dich gibt."
		BS.Ending.STAKED:
			end_title = "GEPFÄHLT"
			end_text = "Eschenholz zwischen den Rippen. Du kannst dich nicht rühren, nur sehen: das grelle Kalklicht, Lederhandschuhe, ein Sargwagen ohne Wappen. Die Lichtwache bringt dich zur Gasanstalt an der Glocksee. Hanna Wehrle wartet schon."
	print("Nacht endet: Ausgang %d, Blut %.0f, Vitalitaet %.0f, Menschlichkeit %.1f" % [why, game.campaign.blood if game else -1.0, game.campaign.health if game else -1.0, game.campaign.humanity if game else -1.0])
	night_ended.emit(why)

## Tagphase: Blutnote verfliegt, ein Blutraum (UE EnterDay).
func enter_day() -> void:
	if game == null:
		return
	phase = BS.Phase.DAY
	var c := game.campaign
	c.note = BS.Note.NONE
	c.note_effect = BS.Note.NONE
	c.gasometer_sabotaged = false
	day_dream = ""
	for dr in c.dreams_unlocked:
		if not c.dreams_seen.has(dr):
			day_dream = dr
			c.dreams_seen.append(dr)
			break
	if day_dream.is_empty() and c.night == 1 and not c.dreams_seen.has("traum_burgstrasse"):
		day_dream = "traum_burgstrasse"
		c.dreams_seen.append(day_dream)
	game.save_game()

## Naechste Nacht: Auftraege der Gebundenen, Tageshunger, Schleier verblasst (UE StartNextNight).
func start_next_night() -> void:
	if game == null:
		return
	var c := game.campaign
	day_report.clear()
	for b in c.bound:
		b.dependency = minf(100.0, b.dependency + 4.0)
		match b.task:
			BS.BoundTask.INFORMATIONEN:
				game.set_flag("info_nacht_%d" % c.night)
				game.add_potency(0.25)
				b.last_result = "hat sich umgehört und bringt Gerüchte über die Höfe mit."
			BS.BoundTask.EINKAUFEN:
				var arzt := b.skill == BS.BoundSkill.WUNDARZT
				c.blood_bags += 3 if arzt else 1
				if not arzt:
					c.money = maxi(0, c.money - 2)
				b.last_result = "hat drei Flaschen Aderlassblut aus dem Praxiskeller gebracht." if arzt else "hat beim Barbier eine Flasche Aderlassblut gekauft (–2 Taler)."
			BS.BoundTask.SABOTAGE:
				var pd := b.skill == BS.BoundSkill.POLIZEIDIENER
				game.add_schleier(c.district as BS.District, -15.0 if pd else -6.0)
				b.last_result = "hat eine Anzeige im Polizeibuch verschwinden lassen." if pd else "hat Spuren verwischt und Zeugen eingeschüchtert."
			BS.BoundTask.ZEITUNG:
				var sz := b.skill == BS.BoundSkill.SETZERIN
				game.add_schleier(c.district as BS.District, -22.0 if sz else -8.0)
				b.last_result = "hat die Meldung über die Tote aus dem Satz genommen – die Hannoversche Zeitung schweigt." if sz else "hat einen Redakteur bestochen."
			_:
				b.last_result = "hat geschlafen."
		if b.task != BS.BoundTask.KEINE:
			day_report.append("%s %s" % [b.name, b.last_result])
		b.task = BS.BoundTask.KEINE
	c.blood = maxf(10.0, c.blood - 12.0)
	c.health = 100.0
	for i in c.schleier.size():
		c.schleier[i] = maxf(0.0, c.schleier[i] - 15.0)
	c.night += 1
	var sh := game.shelter(c.current_shelter)
	if sh != null:
		c.district = sh.district
	_loaded_district = -1
	start_night()

## Viertel wechseln (andere Bezirke folgen mit Phase 5; bis dahin nur Zeit und Meldung).
func travel_to(d: BS.District) -> void:
	if game == null or d == game.campaign.district:
		return
	var kutscher := game.has_bound_skill(BS.BoundSkill.KUTSCHER)
	var cost := 15.0 if kutscher else 40.0
	game_minute += cost
	toast("%s · %.0f Minuten unterwegs%s (andere Viertel folgen in Phase 5)" % [GameData.district_name(d), cost, " (dein Kutscher)" if kutscher else ""], COL_GOLD, 4.0)

# ---------------------------------------------------------------- Bevoelkerung

func _clear_actors() -> void:
	for n in npcs.duplicate():
		if is_instance_valid(n):
			n.queue_free()
			n.director = null
	npcs.clear()
	speech.clear()
	if is_instance_valid(city_life):
		if city_life.get_parent() != null:
			city_life.get_parent().remove_child(city_life)
		city_life.queue_free()
	city_life = null
	for node: Node in [particles, breakables]:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	particles = null
	breakables = null

## Partikelstreuung (ohne Welt wirkungslos): speed/up in m/s, size in m.
func burst(type: Particles.Type, at: Vector3, n: int, speed: float, up: float, life: float, size: float) -> void:
	if particles != null:
		particles.burst(type, at, n, speed, up, life, size)

## Zerlegt Kisten, Faesser und Zaunfelder; der Laerm lockt Zeugen an. Liefert die Anzahl.
func break_at(p: Vector2, z: float, radius: float, push: Vector2, strength: float) -> int:
	if breakables == null:
		return 0
	var broken := breakables.break_in_radius(p, z, radius, push, strength)
	for at in broken:
		alarm(at, float(breakables.tuning.noise_radius))
	return broken.size()

## Regnet es heute Nacht? (UE RainTonight)
func rain_tonight() -> bool:
	if game == null or not game.campaign.rain:
		return false
	return game.campaign.night <= 1 or (game.campaign.night * 7 + 3) % 3 != 0

## Alle Figuren des Grundrisses setzen, danach das Stadtleben (nur mit Spielwelt).
func spawn_population() -> void:
	if layout == null:
		return
	_clear_actors()
	var uid := 1
	for d in layout.spawns:
		spawn_npc(d, uid)
		uid += 1
	if world_root != null:
		particles = Particles.new()
		world_root.add_child(particles)
		breakables = Breakables.new()
		breakables.particles = particles
		world_root.add_child(breakables)
		breakables.build(layout, ground_z if ground_z.is_valid() else func(_p: Vector2) -> float: return 0.0)
		city_life = CityLife.new()
		city_life.name = "Stadtleben"
		city_life.director = self
		world_root.add_child(city_life)
		city_life.setup()

## Figur aus einer Spawn-Beschreibung setzen (UE SpawnNPC).
func spawn_npc(def: Dictionary, uid: int = -1) -> NPC:
	if layout == null:
		return null
	if uid < 0:
		uid = 100000 + rng.randi_range(0, 899999)
	var d := def.duplicate()
	var p: Vector2 = d.get("p", Vector2.ZERO)
	if bool(d.get("random_node", false)) and layout.nodes.size() > 0:
		var node := 0
		for t in 30:
			node = rng.randi_range(0, layout.nodes.size() - 1)
			p = layout.nodes[node]
			if p.distance_to(layout.player_start) > 9500.0:
				break
		d["node"] = node
	d["p"] = p
	var n := NPC.new()
	n.director = self
	n.game = game
	n.init_from(d, uid)
	var yaw := float(d.get("yaw", -1000.0))
	if yaw < -999.0:
		yaw = rng.randf_range(0.0, 360.0)
	if world_root != null:
		world_root.add_child(n)
		n.global_position = WorldLayout.to_3d(p, 20.0)
	else:
		n.position = WorldLayout.to_3d(p, 20.0)
	n.set_yaw_ue(yaw)
	if sight:
		n.set_glow(true)
	register_npc(n)
	return n

## Figur anmelden.
func register_npc(n: NPC) -> void:
	if not npcs.has(n):
		npcs.append(n)

## Figur abmelden.
func unregister_npc(n: NPC) -> void:
	npcs.erase(n)

## Figur entfernen (Heimgang, Wirkung npc_remove, Selbsttest).
func remove_npc(n: NPC) -> void:
	if n == null:
		return
	unregister_npc(n)
	if is_instance_valid(n):
		n.director = null
		n.queue_free()

## Beute einer besiegten Figur als Fundstueck (UE ABSNPC::SpawnDrops).
func spawn_drops(n: NPC) -> void:
	if game == null:
		return
	var p := n.pos2d() + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40))
	if n.drop_weapon != "" and Weapons.exists(n.drop_weapon) and not game.campaign.weapons.has(n.drop_weapon):
		_drop_n += 1
		_add_interactable(IKind.PICKUP, "weapon_%s_drop%d" % [n.drop_weapon, _drop_n], Weapons.get_def(n.drop_weapon).name, p, 150.0, "")
	if n.drop_bullets and game.campaign.pistol:
		_drop_n += 1
		_add_interactable(IKind.PICKUP, "pickup_kugeln_drop%d" % _drop_n, "Kugeln und Zündhütchen", p + Vector2(35, 35), 150.0, "")

func _spawn_police_patrol() -> void:
	if layout == null or layout.routes.is_empty():
		return
	for i in 2:
		var r := (i + 1) % layout.routes.size()
		spawn_npc({"kind": "watchman", "name": "Nachtwächter", "note": "angst", "route": r, "p": layout.routes[r][0], "state": "patrol", "special": "streife"})
	toast("Gerüchte machen die Runde, die Zeitung meldet einen Leichenfund. Mehr Nachtwächter.", COL_RED, 4.0)

func _spawn_task_force() -> void:
	if layout == null or player == null or layout.nodes.is_empty():
		return
	for i in 3:
		var node := 0
		for t in 20:
			node = rng.randi_range(0, layout.nodes.size() - 1)
			if layout.nodes[node].distance_to(player.pos2d()) > 5000.0:
				break
		var n := spawn_npc({"kind": "lichtwache", "name": "Polizeikommando", "faction": "lichtwache", "note": "wut", "p": layout.nodes[node], "state": "search"})
		if n != null:
			n.alert(player.global_position)
			n.state = BS.NPCState.SEARCH
			n.state_t = 20.0
	toast("Ein Polizeikommando der Lichtwache ist auf deiner Spur!", COL_RED, 5.0)

# ---------------------------------------------------------------- Bedienpunkte

func _add_interactable(k: int, id: String, label: String, p: Vector2, radius: float, text: String) -> Interactable:
	var it := Interactable.new()
	it.kind = k
	it.id = id
	it.label = label
	it.p = p
	it.radius = radius
	it.text = text
	it.open = k == IKind.VALVE
	interactables.append(it)
	return it

## Bedienpunkte aus dem Grundriss (UE ABSWorldBuilder: Fass, Blutspur, Marker, Schieber, Kohlenbecken).
func _build_interactables() -> void:
	interactables.clear()
	if layout == null:
		return
	for b in layout.boxes:
		if b.kind == WorldLayout.Kind.BARREL:
			_add_interactable(IKind.BIN, b.id, "Fass", b.r.get_center(), 230.0, "")
	for lo in layout.lore:
		var it := _add_interactable(IKind.LORE, lo.id, "Blutspur", lo.p, 240.0, lo.text)
		it.used = game != null and game.campaign.lore_found.has(lo.id)
	for mk in layout.markers:
		var id: String = mk.id
		var k := IKind.MARKER
		if id.begins_with("shelter_"):
			k = IKind.SHELTER
		elif id.begins_with("travel_"):
			k = IKind.TRAVEL
		elif id.ends_with("_door"):
			k = IKind.DOOR
		elif id.begins_with("pickup_") or id.begins_with("weapon_"):
			k = IKind.PICKUP
		if id.begins_with("weapon_"):
			var wid := id.substr(7).get_slice("_", 0)
			if game != null and wid != Weapons.PISTOL_ID and game.campaign.weapons.has(wid):
				continue
		_add_interactable(k, id, mk.label, mk.p, float(mk.radius), "")
	for v in layout.valves:
		var it := _add_interactable(IKind.VALVE, v.id, "Gasschieber · %s" % v.get("street", ""), v.p, 200.0, String(v.get("street", "")))
		it.open = game == null or not game.campaign.closed_valves.has(v.id)
	var fi := 0
	for f in layout.fires:
		_add_interactable(IKind.FIRE, "fire_%d" % fi, "Kohlenbecken", f, 120.0, "")
		fi += 1

## Bedienpunkt zur Kennung oder null.
func find_interactable(id: String) -> Interactable:
	for it in interactables:
		if it.id == id:
			return it
	return null

## Naechster Bedienpunkt, in dessen Radius p liegt (UE NearestInteractable).
func nearest_interactable(p: Vector2, max_dist: float, only_usable: bool) -> Interactable:
	var best: Interactable = null
	var best_d := max_dist
	for it in interactables:
		if only_usable and it.used and (it.kind == IKind.LORE or it.kind == IKind.PICKUP):
			continue
		var d := p.distance_to(it.p)
		if d <= maxf(it.radius, 0.0) and d < best_d:
			best_d = d
			best = it
	return best

## Bedienpunkt vor der Spielfigur (ohne Feuer und Blutspuren; UE FocusInteractable).
func focus_interactable() -> Interactable:
	if player == null:
		return null
	var it := nearest_interactable(player.pos2d(), 600.0, true)
	if it != null and (it.kind == IKind.FIRE or it.kind == IKind.LORE):
		return null
	return it

## Naechste Laterne (Index) im Umkreis oder -1.
func nearest_lamp(p: Vector2, max_dist: float) -> int:
	var best := -1
	var best_d := max_dist
	if layout == null:
		return -1
	for i in layout.lamps.size():
		var d := p.distance_to(layout.lamps[i].p)
		if d < best_d:
			best_d = d
			best = i
	return best

func _on_lore_found(it: Interactable) -> void:
	it.used = true
	if not game.campaign.lore_found.has(it.id):
		game.campaign.lore_found.append(it.id)
	lore_this_night += 1
	game.add_potency(0.5)
	toast("Blutspur: %s" % it.text, COL_BLOOD, 6.0)
	if game.is_gift_unlocked("blutraum"):
		if not game.campaign.dreams_unlocked.has("traum_1824"):
			game.campaign.dreams_unlocked.append("traum_1824")
		toast("Das Blut erzählt mehr. Ein Blutraum wartet auf den Tag.", COL_SOFT, 3.0)
	if game.campaign.lore_found.size() >= 3 and not game.campaign.dreams_unlocked.has("traum_1824"):
		game.campaign.dreams_unlocked.append("traum_1824")

## Bedienpunkt benutzen (UE OnInteract).
func on_interact(it: Interactable) -> void:
	if it == null or game == null:
		return
	var c := game.campaign
	game.set_flag("used_%s" % it.id)
	var d := _data()
	match it.kind:
		IKind.DOOR:
			if not it.open and not game.has_flag("eingeladen_%s" % it.id):
				toast("Verriegelt. Ein Zettel: »Dr. Haller – Nachtglocke ab 3 Uhr.«" if it.id == "haller_door" else "Bewohnt. Ohne Einladung kommst du hier nicht hinein.", COL_SOFT, 3.0)
			elif layout != null and not layout.find_portal(it.id).is_empty():
				enter_portal(layout.find_portal(it.id))
			elif d != null and d.dialog(it.id) != null:
				start_dialog(it.id)
		IKind.SHELTER:
			var sh := game.shelter(it.id)
			if sh == null or not sh.unlocked:
				toast("Dieser Unterschlupf gehört dir (noch) nicht.", COL_SOFT)
			elif not sh.blackout:
				toast("Ohne Verdunkelung verbrennt dich hier der Tag. Ausbauen kannst du in der Tagphase.", COL_GOLD, 4.0)
			elif game_minute < 28.0 * 60.0:
				toast("Noch ist es zu früh zum Schlafen. Ab 04:00 – die Nacht ist lang im Oktober.", COL_SOFT)
			else:
				c.current_shelter = sh.id
				end_night(BS.Ending.WIN)
		IKind.TRAVEL:
			if not game.has_flag("reisen_frei"):
				toast("Heute Nacht kommst du hier nicht weg. Erst musst du den Morgen überleben.", COL_SOFT, 3.0)
			else:
				game.set_flag("ui_travel")
		IKind.PICKUP:
			if it.used:
				return
			if it.id.begins_with("weapon_"):
				var wid := it.id.substr(7).get_slice("_", 0)
				var w := Weapons.get_def(wid)
				it.used = true
				if wid == Weapons.PISTOL_ID:
					var had := c.pistol
					c.pistol = true
					c.bullets += 6
					if not had:
						c.pistol_loaded = true
					toast("Noch eine Pistole. Du nimmst Pulver und sechs Kugeln heraus." if had else "%s gefunden, geladen, sechs Kugeln dazu. %s" % [w.name, w.desc], COL_SOFT, 6.0)
				elif c.weapons.has(wid):
					toast("Einen %s hast du schon." % w.name, COL_SOFT, 2.0)
				else:
					c.weapons.append(wid)
					if player != null:
						player.equip_weapon(wid, true)
					toast("%s gefunden. %s  [X] Waffe wechseln" % [w.name, w.desc], COL_SOFT, 6.0)
				print("Waffe aufgehoben: %s" % wid)
			elif it.id.begins_with("pickup_kugeln"):
				it.used = true
				c.bullets += 6
				toast("Sechs Kugeln mit Zündhütchen eingesteckt." if c.pistol else "Kugeln und Zündhütchen - fehlt nur die Pistole dazu.", COL_SOFT)
			else:
				c.blood_bags += 1
				it.used = true
				toast("Eine Flasche Aderlassblut eingesteckt. [H] trinken.", COL_SOFT)
		IKind.MARKER:
			var pt := layout.find_portal(it.id) if layout != null else {}
			if not pt.is_empty():
				if can_use_portal(pt, it):
					enter_portal(pt)
				elif d != null and d.dialog(it.id) != null:
					start_dialog(it.id)
				else:
					toast("Verschlossen." if String(pt.locked_text).is_empty() else String(pt.locked_text), COL_SOFT, 4.0)
				return
			if d != null and d.dialog(it.id) != null:
				start_dialog(it.id)
			else:
				toast(it.label, COL_SOFT, 2.0)
		IKind.VALVE:
			toggle_valve(it)

## Gaslaterne loeschen bzw. wieder anzuenden (UE ToggleLamp).
func toggle_lamp(i: int) -> void:
	if layout == null or player == null or i < 0 or i >= layout.lamps.size():
		return
	if bool(layout.lamps[i].get("broken", false)):
		return
	if lamp_out.size() < layout.lamps.size():
		lamp_out.resize(layout.lamps.size())
	if lamp_lit(i):
		lamp_out[i] = 1
		toast("Ein Griff wie tausendmal zuvor: Hahn zu. Die Flamme stirbt mit einem Seufzer.", COL_SOFT, 2.5)
		if witnessed(player.global_position, null, false):
			add_schleier(2.0, "Jemand hat gesehen, wie du die Laterne gelöscht hast.")
	else:
		lamp_out[i] = 0
		if lamp_lit(i):
			toast("Du zündest die Laterne wieder an. Alte Gewohnheit.", COL_SOFT, 2.0)
		else:
			toast("Kein Gas – der Schieber dieser Gasse ist zu.", COL_SOFT, 2.0)
		game_minute += 1.0

## Gasschieber auf- bzw. zudrehen (UE ToggleValve).
func toggle_valve(v: Interactable) -> void:
	if v == null or game == null or layout == null:
		return
	var open_now := not v.open
	v.open = open_now
	var n := 0
	for i in layout.lamps.size():
		if String(layout.lamps[i].get("valve", "")) == v.id:
			n += 1
	game_minute += 3.0
	if not open_now:
		v.closed_at = game_minute
		if not game.campaign.closed_valves.has(v.id):
			game.campaign.closed_valves.append(v.id)
		toast("Du kennst jeden Schieber. Dreimal links, bis es klemmt – %s liegt im Dunkeln (%d Laternen)." % [v.text, n], COL_GOLD, 4.0)
	else:
		v.closed_at = -1.0
		game.campaign.closed_valves.erase(v.id)
		toast("Gas strömt wieder. %s: der Lampenwärter muss jetzt neu anzünden." % v.text, COL_SOFT, 3.0)
		for i in layout.lamps.size():
			if String(layout.lamps[i].get("valve", "")) == v.id and i < lamp_out.size():
				lamp_out[i] = 1

# ---------------------------------------------------------------- Kuss

## Darf die Figur gebissen werden? why erhaelt den Grund (UE CanBite).
func can_bite(n: NPC, why: Array = []) -> bool:
	if n == null or game == null:
		return false
	var no := func(w: String) -> bool:
		why.clear()
		why.append(w)
		return false
	if n.kind == BS.NPCKind.ALLY:
		return no.call("Nicht ihn. Nicht jetzt.")
	if n.state == BS.NPCState.DEAD or n.state == BS.NPCState.HIDDEN:
		return no.call("")
	if n.pool < 4.0:
		return no.call("Da ist nichts mehr.")
	if n.kind == BS.NPCKind.RAT and game.campaign.blood >= 59.0:
		return no.call("Tierblut stillt dich nicht mehr.")
	if n.kind == BS.NPCKind.VAMPIRE and n.state != BS.NPCState.STUNNED:
		return no.call("Ein Vampir. Erst niederringen.")
	if n.is_hostile_kind() and n.is_alerted():
		return no.call("Er ist gewarnt. Greif ihn von hinten an.")
	return true

## Art des Trinkens fuer das Opfer (UE DoBite).
func feed_method_for(t: NPC) -> int:
	if t.kind == BS.NPCKind.RAT:
		return Feed.RAT
	if t.kind == BS.NPCKind.VAMPIRE and t.state == BS.NPCState.STUNNED:
		return Feed.DIABLERIE
	if t.state == BS.NPCState.STUNNED:
		return Feed.FINISHER
	if t.state == BS.NPCState.CHARMED:
		return Feed.SEDUCTION
	if t.herd or (game != null and game.campaign.herd.has(t.npc_name)):
		return Feed.HERD
	return Feed.AMBUSH

## Kuss beginnen (UE StartKiss).
## Abstand beim Biss (cm): beide Kapseln beruehren sich.
const EMBRACE_CM := 69.0

func start_kiss(n: NPC, method: int = -1) -> void:
	if n == null or player == null or game == null or phase != BS.Phase.PLAY or not can_bite(n):
		return
	if method < 0:
		method = feed_method_for(n)
	kiss_target = n
	kiss_method = method
	kiss_p = 0.0
	kiss_violent = n.attacked_by_player
	kiss_speed = _s("kiss_speed", 0.34) + _s("kiss_speed_per_stage", 0.08) * game.hunger_stage()
	match method:
		Feed.SEDUCTION:
			kiss_speed *= 0.6
		Feed.REMOTE:
			kiss_speed *= 0.55
		Feed.FINISHER:
			kiss_speed = 2.4
		Feed.RAT:
			kiss_speed = 0.9
		Feed.DIABLERIE:
			kiss_speed *= 0.8
	n.begin_kiss()
	phase = BS.Phase.KISS
	player.velocity = Vector3.ZERO
	if method != Feed.REMOTE:
		var to := n.pos2d() - player.pos2d()
		player.face_2d(to)
		n.face_2d(-to)

## Kuss vorzeitig loesen (zweiter Druck auf Biss).
func stop_kiss() -> void:
	if phase != BS.Phase.KISS or kiss_target == null:
		return
	_finish_kiss(false)

## Kuss erzwungen beenden (Schlag, Stoerung).
func force_kiss_stop(why: String) -> void:
	if phase != BS.Phase.KISS:
		return
	toast(why, COL_RED, 2.5)
	_finish_kiss(false)

func _tick_kiss(dt: float) -> void:
	if kiss_target == null or not is_instance_valid(kiss_target) or game == null or player == null:
		phase = BS.Phase.PLAY
		kiss_target = null
		return
	kiss_p += kiss_speed * dt
	_embrace(dt)
	_gulp_t -= dt
	if _gulp_t <= 0.0:
		_gulp_t = 0.45
		if kiss_method != Feed.REMOTE:
			burst(Particles.Type.BLOOD, kiss_target.global_position + Vector3(0, 0.6, 0), 2, 0.4, 0.6, 0.5, 0.03)
	for n in npcs:
		if n != kiss_target and is_instance_valid(n) and n.is_alerted() and n.pos2d().distance_to(player.pos2d()) < 220.0:
			force_kiss_stop("Ein Schlag reißt dich los!")
			player.take_hit(10.0, n.global_position)
			return
	if kiss_p >= 1.0:
		_finish_kiss(true)

## Beim Biss stehen beide Brust an Brust (nur Darstellung; beim Fernbiss nicht).
func _embrace(dt: float) -> void:
	# Sitzende und Schlafende bleiben, wo sie sind
	if kiss_method == Feed.REMOTE or kiss_method == Feed.RAT or kiss_target.sit or not kiss_target.is_inside_tree():
		return
	var ahead := player.pos2d() + player.facing2d() * EMBRACE_CM
	var step := ahead - kiss_target.pos2d()
	step *= minf(1.0, dt * 10.0)
	kiss_target.global_position += WorldLayout.to_3d(step, 0.0) - WorldLayout.to_3d(Vector2.ZERO, 0.0)

func _finish_kiss(killed: bool) -> void:
	var n := kiss_target
	kiss_target = null
	phase = BS.Phase.PLAY
	if game == null or n == null or not is_instance_valid(n):
		return
	var c := game.campaign
	var frac := clampf(kiss_p, 0.0, 1.0)
	var stage_before := game.hunger_stage()
	var gain := 0.0
	var human := n.is_human()
	feeds_this_night += 1
	game.add_var("feeds", 1.0)
	if kiss_method == Feed.FINISHER:
		killed = true
	if n.kind == BS.NPCKind.RAT:
		gain = minf(n.pool, maxf(0.0, 59.0 - c.blood))
		if n.animal == BS.Animal.PFERD:
			n.pool = maxf(0.0, n.pool - gain)
			n.end_kiss_alive()
		else:
			n.kill()
		if c.first_victim.is_empty():
			c.first_victim = "ratte"
		if n.animal == BS.Animal.PFERD:
			toast("Pferdeblut. Warm, schwer, nach Heu. Das Tier schnaubt, als du von ihm lässt.", COL_SOFT)
		elif n.animal == BS.Animal.TAUBE:
			toast("Eine Dohle. Ein Schluck, nicht mehr.", COL_SOFT)
		else:
			toast("Ratte. Es schmeckt nach Keller und Angst. Es reicht – gerade so.", COL_SOFT)
	elif kiss_method == Feed.DIABLERIE:
		gain = 100.0
		n.kill()
		game.add_potency(5.0)
		game.add_humanity(-3.0)
		game.set_flag("diablerie")
		add_schleier(15.0)
		toast("Diablerie. %s' Erinnerungen fluten dich. Kein Hof wird dir das verzeihen. (Menschlichkeit -3)" % n.npc_name, COL_BLOOD, 6.0)
	else:
		gain = n.pool + 10.0 if killed else n.pool * frac
		if kiss_method == Feed.HERD:
			gain *= 1.3
		if killed:
			n.kill()
			c.kills += 1
			game.add_potency(1.0)
			var petzold := n.special == "petzold"
			game.add_humanity(-3.0 if petzold else -2.0)
			if petzold:
				toast("Witwe Petzold. Die Suppe im Henkeltopf wird kalt. (Menschlichkeit -3)", COL_BLOOD, 5.0)
			else:
				toast("%s ist tot. (Menschlichkeit -2)" % n.npc_name, COL_BLOOD, 4.0)
			flash(1.0)
			shake(0.6)
			if kiss_method == Feed.FINISHER:
				c.health = minf(100.0, c.health + 40.0)
				add_schleier(6.0, "Blutfinisher")
			else:
				add_schleier(8.0)
		else:
			n.pool = maxf(0.0, n.pool * (1.0 - frac * 0.8))
			n.end_kiss_alive()
			if stage_before >= 2:
				c.spared += 1
			if stage_before >= 3:
				game.add_humanity(0.25)
				toast("Du hast aufgehört, obwohl alles in dir schrie. (Menschlichkeit +¼)", COL_GOLD)
		if kiss_violent and human:
			game.add_humanity(-1.0)
			toast("Gewalt vor dem Biss. (Menschlichkeit -1)", COL_RED)
		if c.first_victim.is_empty():
			if n.special == "totengraeber":
				c.first_victim = "totengraeber"
			elif human and n.kind == BS.NPCKind.BEGGAR:
				c.first_victim = "bettler"
			elif n.special == "petzold":
				c.first_victim = "petzold"
			elif human:
				c.first_victim = "mensch"
		if n.kind == BS.NPCKind.VAMPIRE:
			game.register_blood_drink(n.npc_name)
		if n.note != BS.Note.NONE and frac >= 0.25:
			c.note = n.note
			c.note_effect = (rng.randi_range(1, 4) as BS.Note) if n.note == BS.Note.RAUSCH else n.note
			if frac >= 0.55 or killed:
				game.add_potency(0.5)
			toast("Blutnote %s – %s bis Sonnenaufgang." % [GameData.note_name(n.note), GameData.note_effect(c.note_effect as BS.Note)], GameData.note_color(n.note), 4.0)
			if n.note == BS.Note.RAUSCH and c.announce_drugs:
				toast("Hinweis: Dieses Blut enthält Branntwein oder Laudanum (Rausch).", COL_SOFT, 3.0)
		if game.is_gift_unlocked("erinnerung") and human:
			toast("Erinnerung von %s: eine Kammer unterm Dach, Talglicht, jemand ruft einen Namen, der nicht deiner ist." % n.npc_name, COL_SOFT, 4.0)
			game.add_potency(0.25)
		if kiss_method == Feed.AMBUSH or kiss_method == Feed.FINISHER or kiss_method == Feed.REMOTE:
			if witnessed(n.global_position, n, killed):
				add_schleier(12.0, "Zeugen! Der Schleier reißt.")
	c.blood = clampf(c.blood + gain, 0.0, 100.0)
	float_text((player.global_position if player != null else n.global_position) + Vector3(0, 1.3, 0), "+%d BLUT" % roundi(gain), COL_BLOOD, 1.6)

## Aderlassblut aus der Flasche trinken (Taste H; UE DrinkBloodBag).
func drink_blood_bag() -> void:
	if game == null or phase != BS.Phase.PLAY or _blood_bag_t > 0.0:
		return
	if game.campaign.blood_bags <= 0:
		toast("Kein Aderlassblut mehr.", COL_SOFT, 1.8)
		return
	game.campaign.blood_bags -= 1
	_blood_bag_t = 2.0
	game.campaign.blood = minf(100.0, game.campaign.blood + 15.0)
	game_minute += 5.0
	toast("Aderlassblut aus der Flasche. Kalt, ohne Note, ohne Geschichte.", COL_SOFT)

# ---------------------------------------------------------------- Spielschleife

func _process(_delta: float) -> void:
	# Echtzeit, damit Trefferstopp und Zeitlupe nicht sich selbst verlangsamen
	var now := Time.get_ticks_usec()
	var real_dt := minf((now - _last_usec) / 1e6, 0.1)
	_last_usec = now
	_clock += real_dt
	shake_amt = maxf(0.0, shake_amt - real_dt * 2.2)
	flash_amt = maxf(0.0, flash_amt - real_dt * 2.0)
	burn_amt = maxf(0.0, burn_amt - real_dt * 1.5)
	portal_fade = maxf(0.0, portal_fade - real_dt * 2.2)
	sight_k = move_toward(sight_k, 1.0 if sight else 0.0, real_dt * 6.0)
	rage_k = move_toward(rage_k, 1.0 if rage else 0.0, real_dt * 3.0)
	if phase == BS.Phase.END:
		dark_amt = minf(0.75, dark_amt + real_dt * 0.5)
	elif phase == BS.Phase.PLAY or phase == BS.Phase.KISS:
		dark_amt = maxf(0.0, dark_amt - real_dt)
	if banner_t < banner_l:
		banner_t += real_dt
	elif not banner_queue.is_empty():
		var q: Dictionary = banner_queue.pop_front()
		banner(q.title, q.sub, q.l)
	_hit_stop_left -= real_dt
	_slow_left -= real_dt
	var scale := 1.0
	if phase == BS.Phase.PLAY:
		if _slow_left > 0.0:
			scale = _slow_scale
		if _hit_stop_left > 0.0:
			scale = minf(scale, _hit_stop_scale)
	Engine.time_scale = scale
	for i in range(npcs.size() - 1, -1, -1):
		if not is_instance_valid(npcs[i]):
			npcs.remove_at(i)
	if not _paused():
		for i in range(speech.size() - 1, -1, -1):
			speech[i].t += real_dt
			if speech[i].t > speech[i].l or not is_instance_valid(speech[i].who):
				speech.remove_at(i)

func _physics_process(dt: float) -> void:
	if _paused() or game == null:
		return
	tick(dt)

## Ein Schritt der Nacht in Spielzeit (Tests rufen das direkt).
func tick(dt: float) -> void:
	match phase:
		BS.Phase.PLAY:
			_tick_play(dt)
		BS.Phase.KISS:
			game_minute += time_scale * dt
			_tick_kiss(dt)

func _tick_play(dt: float) -> void:
	if game == null or player == null:
		return
	var c := game.campaign
	var game_dt := time_scale * dt
	game_minute += game_dt
	_blood_bag_t -= dt
	_tick_room()
	_tick_routines(dt)
	var hunger := _s("hunger_per_game_minute", 1.0 / 6.0) * game_dt
	if c.note_effect == BS.Note.TRAUER:
		hunger *= 0.5
	c.blood = maxf(0.0, c.blood - hunger)
	var stage := game.hunger_stage()
	if not rage and stage >= 4:
		rage = true
		toast("RASEREI – die Bestie übernimmt!", COL_BLOOD, 3.0)
	if rage and stage < 4:
		rage = false
		toast("Der rote Nebel lichtet sich.", COL_SOFT, 2.0)
	if rage:
		shake(0.25)
	if c.blood <= 0.0:
		end_night(BS.Ending.TORPOR)
		return
	if c.humanity <= 0.0:
		end_night(BS.Ending.BEAST)
		return
	var pp := player.pos2d()
	for it in interactables:
		if it.kind == IKind.LORE and not it.used and it.in_range(pp):
			_on_lore_found(it)
	var hour := floori(game_minute / 60.0)
	if _last_hour < 0:
		_last_hour = hour
	if hour != _last_hour:
		_last_hour = hour
	_tick_schleier(dt)
	_tick_gas_net(dt)
	_tick_fires(dt)
	_tick_sun(dt)
	tick_quests()
	if not _warn5 and game_minute >= _s("dawn_warning_minute", 1770.0):
		_warn5 = true
		toast("05:30 – die Frühmesse läutet bald. Noch eine Stunde bis Sonnenaufgang. Such einen Unterschlupf!", COL_GOLD, 5.0)
	if not _warn6 and game_minute >= _s("dawn_grey_minute", 1800.0):
		_warn6 = true
		toast("06:00 – der Himmel über der Masch wird grau.", COL_RED, 5.0)
	if not _warn630 and game_minute >= _s("sunrise_minute", 1830.0) - 5.0:
		_warn630 = true
		toast("06:25 – die Sonne kommt.", COL_RED, 5.0)
	warning = ""
	if game_minute >= _s("dawn_warning_minute", 1770.0):
		warning = "SONNENAUFGANG IN %d MIN" % maxi(0, ceili(_s("sunrise_minute", 1830.0) - game_minute))

func _tick_schleier(dt: float) -> void:
	var c := game.campaign
	game.add_schleier(c.district as BS.District, -_s("schleier_decay_per_game_minute", 0.15) * time_scale * dt)
	var sch := game.current_schleier()
	if sch >= _s("patrol_threshold", 30.0) and not _patrols_out:
		_patrols_out = true
		_spawn_police_patrol()
	if sch < 20.0 and _patrols_out:
		_patrols_out = false
		for n in npcs.duplicate():
			if is_instance_valid(n) and n.special == "streife" and not n.is_alerted():
				remove_npc(n)
	if sch >= _s("task_force_threshold", 90.0) and not _task_force_out:
		_task_force_out = true
		_spawn_task_force()
		var court := BS.Faction.RAT if c.district == BS.District.ALTSTADT else (BS.Faction.HOF if c.district == BS.District.NEUSTADT else BS.Faction.NONE)
		if court != BS.Faction.NONE and not _task_force_debt:
			_task_force_debt = true
			game.add_debt("Magdalena Kroll" if court == BS.Faction.RAT else "Graf von Wedelstein", court, BS.DebtSize.KLEIN, true,
				"Hat deine Spuren beseitigt, als das Polizeikommando kam.")
			toast("%s belastet dein Schuldbuch: Kleine Schuld." % GameData.faction_name(court), COL_RED, 5.0)
	# Kalklicht der Lichtwache brennt wie die Sonne
	if not player.is_hidden_from_sight() and player.laternenloescher_t <= 0.0:
		var uv := false
		for n in npcs:
			if not is_instance_valid(n) or n.kind != BS.NPCKind.LICHTWACHE or not n.is_alive() or n.is_down() or n.state == BS.NPCState.PUPPET:
				continue
			var to := player.pos2d() - n.pos2d()
			var dist := to.length()
			if dist < _s("limelight_range", 2400.0) * 0.75 and n.facing2d().dot(to / maxf(dist, 1.0)) > cos(deg_to_rad(15.0)) and (layout == null or layout.los(n.pos2d(), player.pos2d())):
				uv = true
		if uv:
			player.burn(_s("limelight_burn_per_second", 22.0), dt, true, BS.Ending.TORPOR)
			burn_amt = maxf(burn_amt, 0.6)
			toast("KALKLICHT! Raus aus dem Kegel!", COL_RED, 1.5)

func _tick_gas_net(dt: float) -> void:
	if layout == null or current_room != "":
		return
	var valves := game.campaign.closed_valves.size()
	var dark := 0
	for i in lamp_out.size():
		if lamp_out[i] != 0:
			dark += 1
	var units := float(valves) + float(dark) / 6.0
	if units > 0.0:
		game.add_schleier(game.campaign.district as BS.District, -_s("dark_street_decay_per_game_minute", 0.25) * minf(units, 6.0) * time_scale * dt)
	if not _dark_reported and (valves >= 2 or dark >= 8):
		_dark_reported = true
		toast("Zu viele dunkle Gassen. Die Gasgesellschaft meldet Sabotage – die Lichtwache rückt aus.", COL_RED, 5.0)
		if not layout.routes.is_empty():
			var r := rng.randi_range(0, layout.routes.size() - 1)
			spawn_npc({"kind": "lichtwache", "name": "Lichtwache", "faction": "lichtwache", "note": "wut", "route": r, "p": layout.routes[r][0], "state": "patrol", "special": "streife"})

func _tick_fires(dt: float) -> void:
	for it in interactables:
		if it.kind == IKind.FIRE and it.p.distance_to(player.pos2d()) < 110.0:
			player.burn(30.0, dt, false, BS.Ending.TORPOR)
			toast("Feuer! Es frisst sich in dein totes Fleisch.", COL_RED, 1.5)

## Ist die Spielfigur in einem sicheren, verdunkelten Unterschlupf?
func player_in_safe_shelter() -> bool:
	if game == null or player == null:
		return false
	var rm := current_room_def()
	if rm != null and rm.shelter != "":
		var sh := game.shelter(rm.shelter)
		if sh != null and sh.unlocked and sh.blackout:
			return true
	for it in interactables:
		if not it.in_range(player.pos2d()):
			continue
		if it.id == "haller_door" and it.open:
			return true
		if it.kind == IKind.SHELTER:
			var sh2 := game.shelter(it.id)
			if sh2 != null and sh2.unlocked and sh2.blackout:
				return true
	return false

func _tick_sun(dt: float) -> void:
	if game_minute < _s("sunrise_minute", 1830.0):
		return
	if player_in_safe_shelter():
		end_night(BS.Ending.WIN)
		return
	# Deckung vor der Sonne: in einem Raum halb, draussen voll (Sonnenstrahl-Abfrage folgt mit Phase 4)
	var exposed := current_room == ""
	player.burn(35.0 if exposed else 5.0, dt, false, BS.Ending.SUNRISE)
	if randf() < 0.35:
		burst(Particles.Type.ASH, player.global_position + Vector3(0, 0.6, 0), 1, 0.3, 0.9, 0.8, 0.04)
	fade_amt = minf(1.0, fade_amt + dt * (0.25 if exposed else 0.05))
	toast("DIE SONNE! Du brennst!" if exposed else "Schatten hält nicht ewig. Ab in einen Unterschlupf!", COL_RED, 1.5)

func _tick_routines(dt: float) -> void:
	_routine_t -= dt
	if _routine_t > 0.0 or player == null:
		return
	_routine_t = 2.0
	var pp := player.pos2d()
	for n in npcs.duplicate():
		if not is_instance_valid(n) or n.leave_at < 0.0 or game_minute < n.leave_at or not n.is_alive() or n.is_down():
			continue
		if n.state != BS.NPCState.WALK and n.state != BS.NPCState.IDLE and n.state != BS.NPCState.PATROL:
			continue
		if n == talk_partner or n == kiss_target or n.pos2d().distance_to(pp) < 2600.0:
			continue
		remove_npc(n)
	if not _early_risers and game_minute >= 28.0 * 60.0 + 45.0:
		_early_risers = true
		for nm in ["Bäckergeselle Konrad", "Milchfrau Auguste", "Kutscher Lampe"]:
			var n := spawn_npc({"kind": "pedestrian", "name": nm, "note": "euphorie", "random_node": true, "state": "walk"})
			if n != null:
				n.intent = "Arbeit. Der Tag fängt an, bevor die Sonne es tut."
		toast("Die ersten Frühaufsteher sind unterwegs. Der Morgen ist nicht mehr weit.", COL_SOFT, 4.0)

# ---------------------------------------------------------------- Innenraeume

## Raum, in dem die Spielfigur steht (oder null).
func current_room_def() -> WorldLayout.Room:
	return layout.find_room(current_room) if (layout != null and current_room != "") else null

## Darf der Durchgang benutzt werden? (need: "open" | "flag:x" | "shelter:id", mit "|" verknuepft)
func can_use_portal(pt: Dictionary, it: Interactable = null) -> bool:
	if game == null:
		return false
	var need := String(pt.get("need", ""))
	if need.is_empty():
		return true
	for part in need.split("|", false):
		if part == "open":
			if (it != null and it.open) or game.has_flag("eingeladen_%s" % pt.id):
				return true
		elif part.begins_with("flag:"):
			if game.has_flag(part.substr(5)):
				return true
		elif part.begins_with("shelter:"):
			var sh := game.shelter(part.substr(8))
			if sh != null and sh.unlocked:
				return true
	return false

## Durch einen Durchgang gehen.
func enter_portal(pt: Dictionary) -> void:
	if player == null or pt.is_empty():
		return
	game_minute += float(pt.get("minutes", 0.5))
	player.place_at(pt.to, float(pt.to_yaw))
	player.global_position.y = 0.2
	portal_fade = 1.0
	_tick_room()

func _tick_room() -> void:
	if layout == null or player == null:
		return
	var rm := layout.room_at(player.pos2d())
	var id := rm.id if rm != null else ""
	if id == current_room:
		return
	current_room = id
	player.set_indoor_camera(rm != null)
	room_changed.emit(id)
	if rm != null:
		toast(rm.name, COL_GOLD, 2.5)

## Ortsname fuer das HUD: Raum oder naechstes Strassenschild am Boden.
func area_name() -> String:
	var rm := current_room_def()
	if rm != null:
		return rm.name
	if layout == null or player == null:
		return ""
	var p := player.pos2d()
	var best := ""
	var best_d := 2600.0
	for lb in layout.labels:
		if not bool(lb.get("flat", false)):
			continue
		var d := p.distance_to(lb.p)
		if d < best_d:
			best_d = d
			best = lb.text
	return best

# ---------------------------------------------------------------- Bedingungen und Wirkungen

## Bedingung pruefen (UE CheckCond).
func check_cond(cd: GameData.Cond) -> bool:
	if game == null:
		return false
	var c := game.campaign
	match cd.type:
		"flag":
			return game.has_flag(cd.s)
		"not_flag":
			return not game.has_flag(cd.s)
		"blood_min":
			return c.blood >= cd.f
		"blood_max":
			return c.blood <= cd.f
		"humanity_min":
			return game.humanity_int() >= int(cd.f)
		"humanity_max":
			return game.humanity_int() <= int(cd.f)
		"hunger_min":
			return game.hunger_stage() >= int(cd.f)
		"hunger_max":
			return game.hunger_stage() <= int(cd.f)
		"time_min":
			return game_minute >= cd.f
		"time_max":
			return game_minute <= cd.f
		"lore_min":
			return c.lore_found.size() >= int(cd.f)
		"night_min":
			return c.night >= int(cd.f)
		"money_min":
			return c.money >= int(cd.f)
		"no_weapon":
			return not c.weapons.has(cd.s)
		"has_pistol":
			return c.pistol
		"bound_max":
			return c.bound.size() <= int(cd.f)
		"imprint":
			return GameData.imprint_name(c.imprint as BS.Imprint).to_lower() == cd.s.to_lower()
		"quest_done":
			return game.quest_status(cd.s) == BS.QuestStatus.DONE
		"quest_active":
			return game.quest_status(cd.s) == BS.QuestStatus.ACTIVE
		"first_victim":
			return c.first_victim == cd.s
		"var_min":
			return game.get_var(cd.s) >= cd.f
		"schleier_max":
			return game.current_schleier() <= cd.f
	return true

## Alle Bedingungen erfuellt?
func check_conds(cs: Array[GameData.Cond]) -> bool:
	for cd in cs:
		if not check_cond(cd):
			return false
	return true

## Wirkungen anwenden; "if_flag"/"if_not_flag" machen eine Wirkung bedingt.
func apply_effects(effects: Array[GameData.Effect]) -> void:
	for e in effects:
		var iff := e.get_s("if_flag")
		var ifnot := e.get_s("if_not_flag")
		if iff != "" and not game.has_flag(iff):
			continue
		if ifnot != "" and game.has_flag(ifnot):
			continue
		apply_effect(e)

## Wirkung aus Effektname und Werten bauen (Selbsttest, Entwicklerkonsole).
static func make_effect(op: String, args: Dictionary) -> GameData.Effect:
	var e := GameData.Effect.new()
	e.op = op
	for k: String in args:
		e.a[k] = str(args[k])
	return e

## Eine Wirkung anwenden (UE ApplyEffect).
func apply_effect(e: GameData.Effect) -> void:
	if game == null:
		return
	var c := game.campaign
	match e.op:
		"set_flag":
			game.set_flag(e.get_s("flag"))
		"clear_flag":
			game.clear_flag(e.get_s("flag"))
		"add_humanity":
			game.add_humanity(e.num("value"))
		"add_schleier":
			add_schleier(e.num("value"), e.get_s("reason"))
		"set_var":
			game.set_var(e.get_s("name"), e.num("value"))
		"add_var":
			game.add_var(e.get_s("name"), e.num("value"))
		"add_debt":
			var sz := e.get_s("size", "klein")
			var size := BS.DebtSize.GROSS if sz == "gross" else (BS.DebtSize.LEBEN if sz == "leben" else BS.DebtSize.KLEIN)
			game.add_debt(e.get_s("party"), BS.parse_faction(e.get_s("faction")), size, e.boolean("owe", true), e.get_s("reason"), e.get_s("demand"))
			toast("Schuldbuch: %s %s %s." % [GameData.debt_size_name(size), "bei" if e.boolean("owe", true) else "von", e.get_s("party")], COL_GOLD, 4.0)
		"add_bound":
			var sk := e.get_s("skill", "wundarzt")
			var skill := BS.BoundSkill.SETZERIN if sk == "setzerin" else (BS.BoundSkill.KUTSCHER if sk == "kutscher" else (BS.BoundSkill.POLIZEIDIENER if sk == "polizeidiener" else BS.BoundSkill.WUNDARZT))
			if game.add_bound(e.get_s("name"), skill, e.boolean("consent", true)):
				toast("%s ist jetzt dein Gebundener (%s)%s." % [e.get_s("name"), GameData.skill_name(skill), "" if e.boolean("consent", true) else " – ohne Einwilligung, Menschlichkeit -1"], COL_GOLD, 5.0)
			else:
				toast("Mehr als drei Gebundene verträgt dein Blut nicht.", COL_SOFT)
		"add_herd":
			if not c.herd.has(e.get_s("name")):
				c.herd.append(e.get_s("name"))
		"relation":
			game.relation(e.get_s("name")).affinity += e.num("value")
		"romance":
			game.relation(e.get_s("name")).romance = e.boolean("value", true)
		"give":
			var item := e.get_s("item")
			var v := roundi(e.num("value", 1.0))
			match item:
				"bloodbags":
					c.blood_bags = maxi(0, c.blood_bags + v)
				"money":
					c.money = maxi(0, c.money + v)
				"blood":
					c.blood = clampf(c.blood + v, 0.0, 100.0)
				"bullets":
					c.bullets = maxi(0, c.bullets + v)
					toast("%d Kugeln eingesteckt." % v, COL_SOFT, 2.5)
				"weapon":
					var wid := e.get_s("id")
					if Weapons.exists(wid):
						var wd := Weapons.get_def(wid)
						if wid == Weapons.PISTOL_ID:
							c.pistol = true
							c.pistol_loaded = true
						else:
							if not c.weapons.has(wid):
								c.weapons.append(wid)
							if player != null:
								player.equip_weapon(wid, false)
						toast("%s erhalten. %s  [X] Waffe wechseln" % [wd.name, wd.desc], COL_GOLD, 5.0)
		"potency":
			game.add_potency(e.num("value", 1.0))
		"note":
			add_note(personalize(e.get_s("text")))
		"rumor":
			_tell_rumor()
		"npc_kill", "npc_remove":
			var sp := e.get_s("special")
			for n in npcs.duplicate():
				if not is_instance_valid(n) or n.special != sp:
					continue
				if e.op == "npc_kill":
					n.kill()
				else:
					remove_npc(n)
		"unlock_gift":
			if not c.bonus_gifts.has(e.get_s("gift")):
				c.bonus_gifts.append(e.get_s("gift"))
			game.auto_equip()
		"start_quest":
			start_quest(e.get_s("quest"))
		"complete_quest":
			complete_quest(e.get_s("quest"))
		"fail_quest":
			game.quest_state(e.get_s("quest")).status = BS.QuestStatus.FAILED
		"decision":
			game.quest_state(e.get_s("quest")).decision = e.get_s("value")
		"toast":
			toast(e.get_s("text"), COL_RED if e.boolean("red") else COL_SOFT, e.num("seconds", 4.0))
		"ending":
			var v2 := e.get_s("value", "win")
			end_night(BS.Ending.SUNRISE if v2 == "sunrise" else (BS.Ending.TORPOR if v2 == "torpor" else (BS.Ending.BEAST if v2 == "beast" else BS.Ending.WIN)))
		"advance_time":
			game_minute += e.num("value")
		"unlock_shelter":
			var sh := game.shelter(e.get_s("shelter"))
			if sh != null:
				sh.unlocked = true
		"set_shelter":
			c.current_shelter = e.get_s("shelter")
		"dialog":
			start_dialog(e.get_s("id"), e.get_s("node"))
		"dream":
			if not c.dreams_unlocked.has(e.get_s("id")):
				c.dreams_unlocked.append(e.get_s("id"))
		"open_door":
			var it := find_interactable(e.get_s("id"))
			if it != null:
				it.open = true
		"invite":
			game.set_flag("eingeladen_%s" % e.get_s("id"))
		"enter":
			if layout != null:
				enter_portal(layout.find_portal(e.get_s("id")))
		"travel":
			travel_to(BS.parse_district(e.get_s("district")))
		"spawn":
			_effect_spawn(e)
		"close_valve", "open_valve":
			var vi := find_interactable(e.get_s("id"))
			if vi != null and vi.open == (e.op == "close_valve"):
				toggle_valve(vi)
		"sabotage_gasometer":
			c.gasometer_sabotaged = true
			game.set_flag("gasometer_sabotiert")
			toast("Der Gasometer an der Glocksee ächzt und sinkt. In der nächsten Nacht liegt die Altstadt im Dunkeln.", COL_RED, 6.0)
		"blackout":
			if layout != null:
				lamp_out.resize(layout.lamps.size())
				lamp_out.fill(1)

func _effect_spawn(e: GameData.Effect) -> void:
	var k := e.get_s("kind", "pedestrian")
	var d := {"kind": k, "name": e.get_s("name", "Fremder"), "special": e.get_s("special"), "faction": e.get_s("faction")}
	var route := roundi(e.num("route", -1.0))
	d["route"] = route
	d["state"] = "patrol" if route >= 0 else ("stand" if k == "ally" else "walk")
	var p := Vector2.ZERO
	if layout != null and route >= 0 and route < layout.routes.size():
		p = layout.routes[route][0]
	if layout != null:
		var mk := layout.find_marker(e.get_s("marker"))
		if not mk.is_empty():
			p = mk.p + Vector2(-120.0, 0.0)
	p += Vector2(e.num("dx") * 100.0, e.num("dy") * 100.0)
	d["yaw"] = e.num("yaw", -1000.0)
	d["sit"] = e.boolean("sit")
	var st := e.get_s("state")
	if st == "stand" or st == "sleep" or st == "walk":
		d["state"] = st
	elif st == "idle":
		d["state"] = "idle"
		d["home"] = p
		d["has_home"] = true
	if e.get_s("note") != "":
		d["note"] = e.get_s("note")
	if p == Vector2.ZERO:
		d["random_node"] = true
	var count := clampi(roundi(e.num("count", 1.0)), 1, 8)
	for i in count:
		var pi := p
		if count > 1 and p != Vector2.ZERO:
			pi = p + Vector2(cos(i * 2.1) * 140.0, sin(i * 2.1) * 140.0)
		d["p"] = pi
		var n := spawn_npc(d)
		if n != null and st == "alert" and player != null:
			n.alert(player.global_position)
	if e.get_s("toast") != "":
		toast(e.get_s("toast"), COL_SOFT, 4.0)

func _tell_rumor() -> void:
	var d := _data()
	var teller := dialog_for(talk_partner) if is_instance_valid(talk_partner) else ""
	var pool: Array[GameData.RumorDef] = []
	if d != null:
		for r in d.rumors:
			if game.has_flag("geruecht_" + r.id):
				continue
			if not r.roles.is_empty() and not r.roles.has(teller):
				continue
			if not check_conds(r.conds):
				continue
			pool.append(r)
	if pool.is_empty():
		rumor_text = "Nichts, was du nicht schon wüsstest. Es ist eine ruhige Nacht. Zu ruhig, wenn du mich fragst."
		return
	var r := pool[rng.randi_range(0, pool.size() - 1)]
	game.set_flag("geruecht_" + r.id)
	rumor_text = personalize(r.text)
	add_note(rumor_text)
	apply_effects(r.effects)

# ---------------------------------------------------------------- Quests

## Quest beginnen (Banner NEUE MISSION / FRAKTIONSAUFTRAG / NEBENMISSION).
func start_quest(id: String, _from_night_start: bool = false) -> void:
	var d := _data()
	if game == null or d == null:
		return
	var q := d.quest(id)
	if q == null:
		return
	var s := game.quest_state(id)
	if s.status == BS.QuestStatus.ACTIVE:
		return
	s.status = BS.QuestStatus.ACTIVE
	s.step = 0
	s.fired_events.clear()
	apply_effects(q.on_start)
	if q.type == BS.QuestType.MAIN and main_quest_id.is_empty():
		main_quest_id = id
	banner("NEUE MISSION" if q.type == BS.QuestType.MAIN else ("FRAKTIONSAUFTRAG" if q.type == BS.QuestType.FACTION else "NEBENMISSION"), q.title, 4.0)

## Quest abschliessen.
func complete_quest(id: String) -> void:
	var d := _data()
	if game == null or d == null:
		return
	var q := d.quest(id)
	var s := game.quest_state(id)
	if s.status == BS.QuestStatus.DONE:
		return
	s.status = BS.QuestStatus.DONE
	if main_quest_id == id:
		main_quest_id = ""
	if q != null:
		banner("MISSION ABGESCHLOSSEN", q.title, 4.0)
		apply_effects(q.on_complete)

## Ist der Questschritt erfuellt? (UE StepDone)
func step_done(step: GameData.QuestStep) -> bool:
	if game == null or player == null:
		return false
	var c := game.campaign
	match step.type:
		"blood_min":
			return c.blood >= step.value
		"time_min":
			return game_minute >= step.value
		"flag":
			return game.has_flag(step.target)
		"lore_min":
			return c.lore_found.size() >= int(step.value)
		"var_min":
			return game.get_var(step.target) >= step.value
		"talk":
			return game.has_flag("talked_%s" % step.target)
		"interact":
			return game.has_flag("used_%s" % step.target)
		"reach":
			var mk := layout.find_marker(step.target) if layout != null else {}
			if mk.is_empty() or mk.p.distance_to(player.pos2d()) > float(mk.radius):
				return false
			for r in step.requires:
				if not check_cond(r.cond):
					if r.toast != "":
						toast(r.toast, COL_SOFT, 3.0)
					return false
			return true
	return false

## Ereignisse und Schritte aller aktiven Quests pruefen (UE TickQuests).
func tick_quests() -> void:
	var d := _data()
	if game == null or d == null:
		return
	var i := 0
	while i < game.campaign.quests.size():
		var qs := game.campaign.quests[i]
		i += 1
		if qs.status != BS.QuestStatus.ACTIVE:
			continue
		var q := d.quest(qs.id)
		if q == null:
			continue
		for ev in q.events:
			var key := qs.id + ":" + ev.id
			if game_minute >= ev.at and not fired_events_this_night.has(key):
				fired_events_this_night.append(key)
				apply_effects(ev.effects)
		if qs.status != BS.QuestStatus.ACTIVE or qs.step < 0 or qs.step >= q.steps.size():
			continue
		var step := q.steps[qs.step]
		if step_done(step):
			print("Quest %s: Schritt '%s' erledigt (%s)" % [qs.id, step.id, GameData.format_time(game_minute)])
			qs.step += 1
			apply_effects(step.on_complete)
			if qs.status == BS.QuestStatus.ACTIVE and qs.step >= q.steps.size():
				complete_quest(qs.id)
			if phase != BS.Phase.PLAY:
				return

## Text des aktuellen Schritts mit {lore}, {blood}, {var:x}.
func step_text(q: GameData.QuestDef, s: CampaignData.QuestState) -> String:
	if s.step < 0 or s.step >= q.steps.size():
		return ""
	var step := q.steps[s.step]
	var t := step.text
	for r in step.requires:
		if r.text != "" and not check_cond(r.cond):
			t = r.text
			break
	if game != null:
		t = t.replace("{lore}", str(game.campaign.lore_found.size()))
		t = t.replace("{blood}", str(roundi(game.campaign.blood)))
		var at := t.find("{var:")
		while at >= 0:
			var end := t.find("}", at)
			if end < 0:
				break
			var key := t.substr(at + 5, end - at - 5)
			t = t.substr(0, at) + str(roundi(game.get_var(key))) + t.substr(end + 1)
			at = t.find("{var:")
	return personalize(t)

## Zeile der Hauptmission (oder freie Nacht).
func objective_text() -> String:
	var d := _data()
	if game == null or d == null:
		return ""
	if main_quest_id != "":
		var q := d.quest(main_quest_id)
		for s in game.campaign.quests:
			if q != null and s.id == main_quest_id and s.status == BS.QuestStatus.ACTIVE:
				return step_text(q, s)
	return FREE_NIGHT

## Zielpunkt eines Questschritts: "npc:special", Marker oder Figur mit dieser Kennung.
## Liefert {} oder {"p": Vector2, "label": String}.
func find_target_point(target: String) -> Dictionary:
	if target.is_empty():
		return {}
	if target.begins_with("npc:"):
		var sp := target.substr(4)
		for n in npcs:
			if is_instance_valid(n) and n.special == sp and n.is_alive():
				return {"p": n.pos2d(), "label": n.npc_name}
		return {}
	if layout != null:
		var mk := layout.find_marker(target)
		if not mk.is_empty():
			return {"p": mk.p, "label": mk.label}
	for n in npcs:
		if is_instance_valid(n) and n.special == target and n.is_alive():
			return {"p": n.pos2d(), "label": n.npc_name}
	return {}

## Weg zum Ziel ueber Durchgaenge: {"p", "label", "via_door"} (UE RouteTo).
func route_to(goal: Vector2) -> Dictionary:
	var res := {"p": goal, "label": "", "via_door": false}
	if layout == null or player == null:
		return res
	var pr := layout.room_at(player.pos2d())
	var gr := layout.room_at(goal)
	if pr == gr:
		return res
	var in_room := func(rm: WorldLayout.Room, p: Vector2) -> bool:
		return rm != null and WorldLayout.contains(rm.r.grow(60.0), p)
	var find := func(from: WorldLayout.Room, to: WorldLayout.Room) -> Dictionary:
		for pt in layout.portals:
			var mk := layout.find_marker(pt.id)
			if mk.is_empty():
				continue
			var from_ok: bool = in_room.call(from, mk.p) if from != null else layout.room_at(mk.p) == null
			var to_ok: bool = (pt.room == to.id) if to != null else String(pt.room).is_empty()
			if from_ok and to_ok:
				return pt
		return {}
	var use := func(pt: Dictionary) -> Dictionary:
		var mk := layout.find_marker(pt.id)
		return {"p": mk.p, "label": mk.label, "via_door": true}
	var direct: Dictionary = find.call(pr, gr)
	if not direct.is_empty():
		return use.call(direct)
	for mid in layout.rooms:
		if mid == pr or mid == gr:
			continue
		var a: Dictionary = find.call(pr, mid)
		if a.is_empty():
			continue
		var b: Dictionary = find.call(mid, null) if gr == null else find.call(mid, gr)
		if not b.is_empty():
			return use.call(a)
	if pr != null:
		var out: Dictionary = find.call(pr, null)
		if not out.is_empty():
			return use.call(out)
		for pt in layout.portals:
			var mk := layout.find_marker(pt.id)
			if not mk.is_empty() and in_room.call(pr, mk.p):
				return use.call(pt)
	return res

## Ziele fuer das HUD: Hauptmission zuerst, dann aktive Quests des Bezirks.
## Eintrag: {"quest_id", "title", "text", "main", "waypoint", "wp", "wp_label", "via_door"}.
func get_objectives() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := _data()
	if game == null or d == null:
		return out
	var add := func(q: GameData.QuestDef, s: CampaignData.QuestState) -> void:
		if s.step < 0 or s.step >= q.steps.size():
			return
		var step := q.steps[s.step]
		var o := {"quest_id": q.id, "title": q.title, "text": step_text(q, s), "main": q.type == BS.QuestType.MAIN,
			"waypoint": false, "wp": Vector2.ZERO, "wp_label": "", "via_door": false}
		var tgt := step.marker
		if tgt.is_empty() and step.type in ["reach", "interact", "talk"]:
			tgt = step.target
		var tp := find_target_point(tgt)
		if not tp.is_empty():
			var r := route_to(tp.p)
			o.waypoint = true
			o.via_door = r.via_door
			o.wp = r.p if r.via_door else tp.p
			o.wp_label = r.label if r.via_door else tp.label
		out.append(o)
	for s in game.campaign.quests:
		if s.status == BS.QuestStatus.ACTIVE and s.id == main_quest_id:
			var q := d.quest(s.id)
			if q != null:
				add.call(q, s)
	for s in game.campaign.quests:
		if s.status != BS.QuestStatus.ACTIVE or s.id == main_quest_id:
			continue
		var q := d.quest(s.id)
		if q == null or q.draft or q.district != game.campaign.district:
			continue
		add.call(q, s)
	return out

# ---------------------------------------------------------------- Dialoge

## Dialog oeffnen (haelt das Spiel an).
func start_dialog(id: String, node: String = "") -> void:
	var d := _data()
	if d == null:
		return
	var dl := d.dialog(id)
	if dl == null or dl.nodes.is_empty():
		return
	active_dialog = dl
	dialog_node = dl.nodes[0].id if node.is_empty() else node
	_set_paused(true)

## Kennung des offenen Dialogs oder "".
func active_dialog_id() -> String:
	return active_dialog.id if active_dialog != null else ""

## Aktueller Dialogknoten oder null.
func current_dialog_node() -> GameData.DialogNode:
	return active_dialog.find(dialog_node) if active_dialog != null else null

## Sichtbare Antworten (Hunger- und Menschlichkeits-Tags, Bedingungen).
func visible_dialog_options() -> Array[GameData.DialogOption]:
	var out: Array[GameData.DialogOption] = []
	var n := current_dialog_node()
	if n == null or game == null:
		return out
	var stage := game.hunger_stage()
	for o in n.options:
		if o.tag == "ungeduldig" and stage < 1:
			continue
		if o.tag == "bestie" and stage < 3:
			continue
		if o.tag == "einschuechtern" and game.humanity_int() > 3:
			continue
		if not check_conds(o.conds):
			continue
		out.append(o)
	return out

## Antwort waehlen (Index unter den sichtbaren); "end" schliesst und setzt talked_<id>.
func choose_dialog_option(index: int) -> void:
	if active_dialog == null or game == null:
		return
	var did := active_dialog.id
	var opts := visible_dialog_options()
	if index >= 0 and index < opts.size():
		var o := opts[index]
		game_minute += o.minutes
		var nxt := o.next
		if nxt.is_empty() or nxt == "end":
			close_dialog()
			game.set_flag("talked_%s" % did)
		else:
			dialog_node = nxt
		apply_effects(o.effects)
		return
	close_dialog()
	game.set_flag("talked_%s" % did)

## Dialog schliessen (ohne Flag).
func close_dialog() -> void:
	active_dialog = null
	_set_paused(false)

## Dialog-Kennung einer Figur: eigener Dialog, sonst nach Rolle (UE DialogFor).
func dialog_for(n: NPC) -> String:
	var d := _data()
	if n == null or d == null:
		return ""
	if n.special != "" and d.dialog(n.special) != null:
		return n.special
	var id := ""
	match n.kind:
		BS.NPCKind.PEDESTRIAN:
			id = "npc_buergerin" if n.dress else "npc_buerger"
		BS.NPCKind.WATCHMAN:
			id = "npc_nachtwaechter"
		BS.NPCKind.LAMPLIGHTER:
			id = "npc_lampenwaerter"
		BS.NPCKind.BEGGAR:
			id = "npc_totengraeber" if n.special == "totengraeber" else "npc_bettler"
		BS.NPCKind.PHOTOGRAPHER:
			id = "npc_daguerreotypist"
		BS.NPCKind.BOUND:
			id = "npc_gebundener"
	return id if (id != "" and d.dialog(id) != null) else ""

## Ansprechbar? (wach, menschlich, ruhig, mit Dialog)
func can_talk_to(n: NPC) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_alive() or n.is_down() or not n.is_human():
		return false
	match n.state:
		BS.NPCState.ALERT, BS.NPCState.FLEE, BS.NPCState.KISS, BS.NPCState.SLEEP, BS.NPCState.PUPPET, BS.NPCState.COMMANDED, BS.NPCState.SEARCH:
			return false
	if n.is_winding_up() or n.is_staggered():
		return false
	return dialog_for(n) != ""

## Figur ansprechen: zueinander drehen, Dialog oeffnen.
func talk_to(n: NPC) -> void:
	if n == null or player == null:
		return
	var id := dialog_for(n)
	if id.is_empty():
		return
	talk_partner = n
	var to := player.pos2d() - n.pos2d()
	if to.length_squared() > 1.0:
		if not n.sit:
			n.face_2d(to)
			n.velocity = Vector3.ZERO
		player.face_2d(-to)
	start_dialog(id)
