class_name NightDirector
extends Node
## Spielschleife einer Nacht (Port von UE Core/BSNightDirector), Stand Phase 2:
## Phase, Figurenliste, Meldungen, Schleier, Zeugen, Trefferstopp, Zeitlupe, Erschuetterung.
## Zeit, Hunger, Quests und Dialoge folgen in Phase 3. Laeuft als Autoload "Director".

## Meldung am Bildschirmrand (HUD).
signal toast_shown(text: String, color: Color, seconds: float)
## Schwebender Text an einer Weltposition (HUD).
signal float_text_shown(world_pos: Vector3, text: String, color: Color, seconds: float)
## Spielende der Nacht.
signal night_ended(ending: BS.Ending)

var phase: BS.Phase = BS.Phase.PLAY
## Raserei aktiv (Phase 3).
var rage := false
var rage_k := 0.0
var sight_k := 0.0
## Kamera-Erschuetterung 0..1, klingt ab.
var shake_amt := 0.0
var burn_amt := 0.0
var flash_amt := 0.0
var player: PlayerCharacter
var npcs: Array[NPC] = []
var layout: WorldLayout
var game: GameState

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

func _process(_delta: float) -> void:
	# Echtzeit, damit Trefferstopp und Zeitlupe nicht sich selbst verlangsamen
	var now := Time.get_ticks_usec()
	var real_dt := minf((now - _last_usec) / 1e6, 0.1)
	_last_usec = now
	shake_amt = maxf(0.0, shake_amt - real_dt * 2.2)
	flash_amt = maxf(0.0, flash_amt - real_dt * 2.0)
	burn_amt = maxf(0.0, burn_amt - real_dt * 1.5)
	_hit_stop_left -= real_dt
	_slow_left -= real_dt
	var scale := 1.0
	if _slow_left > 0.0:
		scale = _slow_scale
	if _hit_stop_left > 0.0:
		scale = minf(scale, _hit_stop_scale)
	Engine.time_scale = scale
	for i in range(npcs.size() - 1, -1, -1):
		if not is_instance_valid(npcs[i]):
			npcs.remove_at(i)

## Figur anmelden (Spawn).
func register_npc(n: NPC) -> void:
	if not npcs.has(n):
		npcs.append(n)

## Figur abmelden.
func unregister_npc(n: NPC) -> void:
	npcs.erase(n)

## Meldung anzeigen.
func toast(text: String, color: Color = Color(0.9, 0.88, 0.85), seconds: float = 3.0) -> void:
	toast_shown.emit(text, color, seconds)

## Schwebenden Text an einer Weltposition anzeigen.
func float_text(world_pos: Vector3, text: String, color: Color = Color.WHITE, seconds: float = 1.0) -> void:
	float_text_shown.emit(world_pos, text, color, seconds)

## Schleier im aktuellen Bezirk aendern; mit Grund als Meldung.
func add_schleier(amount: float, reason: String = "") -> void:
	if game == null:
		return
	game.add_schleier(game.campaign.district as BS.District, amount)
	if reason != "" and amount > 0.0:
		toast("%s  (Schleier +%d)" % [reason, roundi(amount)], Color(1.0, 0.6, 0.5), 3.0)

## Sieht ein unbeteiligter Mensch die Tat bei pos? (vereinfachte Fassung; Licht und Sichtkegel in Phase 3)
func witnessed(pos: Vector3, victim: NPC, _violent: bool) -> bool:
	var p2 := BSCharacter.to_2d(pos)
	var radius := BSSettings.num("witness_radius", 2200.0)
	for n in npcs:
		if n == victim or not n.is_alive() or n.is_down() or not n.is_human() or n.is_hostile_kind():
			continue
		if n.state == BS.NPCState.SLEEP or n.state == BS.NPCState.COMMANDED or n.state == BS.NPCState.DAZED:
			continue
		var d := n.pos2d().distance_to(p2)
		if d > radius:
			continue
		if layout != null and not layout.los(n.pos2d(), p2):
			continue
		return true
	return false

## Kurzer Trefferstopp: Zeit fuer seconds Echtzeit auf time_scale.
func hit_stop(seconds: float, time_scale: float) -> void:
	_hit_stop_left = maxf(_hit_stop_left, seconds)
	_hit_stop_scale = time_scale

## Zeitlupe (Parade, Konter).
func slow_mo(time_scale: float, seconds: float) -> void:
	_slow_scale = time_scale
	_slow_left = maxf(_slow_left, seconds)

## Kamera erschuettern (0..1).
func shake(amount: float) -> void:
	shake_amt = maxf(shake_amt, amount)

## Roter Bildblitz (Treffer).
func flash(amount: float) -> void:
	flash_amt = maxf(flash_amt, amount)

## Nacht beenden (Phase 3: Tagphase, Spielende).
func end_night(ending: BS.Ending) -> void:
	if phase == BS.Phase.END:
		return
	phase = BS.Phase.END
	night_ended.emit(ending)

## Naechste lebende Figur (Raserei, Phase 3).
func nearest_npc(pos: Vector3, max_dist: float, include_hostile: bool, humans_only: bool) -> NPC:
	var best: NPC = null
	var best_d := max_dist
	var p2 := BSCharacter.to_2d(pos)
	for n in npcs:
		if not n.is_alive() or n.is_down() or (humans_only and not n.is_human()) or (not include_hostile and n.is_hostile_kind()):
			continue
		var d := n.pos2d().distance_to(p2)
		if d < best_d:
			best_d = d
			best = n
	return best
