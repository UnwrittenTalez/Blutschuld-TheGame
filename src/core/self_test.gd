class_name SelfTest
extends Node
## Nachbau des UE-Selbsttests (-BSSelfTest, BSNightDirector::TickSelfTest), Stufen 0-30:
## neues Spiel in der Gruft, Ausgang, Kombo, schwerer Hieb, Ausweichen, Naechte 2-5 mit Hauptmissionen,
## Gebundene ohne Anlass, Eintreiber der Schenke, Gespraech und Geruecht, Waisengericht im Ballhof,
## Waffe in der Gruft, Saebel/Blutung, Parade, Block, Wuchtschlag, Totschlaeger, Pistole und Nachladen.
## Schreibt dieselben SELFTEST-Zeilen wie UE, einschliesslich Stadtleben (Menge, Kutschen, Ueberfall).
## Start: godot --headless --path . -- --bs-selftest

## Fester Zufall der Pistole, damit der Lauf wiederholbar ist (UE: FRand).
const PISTOL_SEED := 1843

var game: GameState
var director: NightDirector
var player: PlayerCharacter
var world_root: Node3D
var _t := 0.0
var _stage := 0

static func log_line(s: String) -> void:
	print("SELFTEST ", s)

func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)   # Echtzeit wie UE (RealDt)
	_tick()

func _find(sp: String) -> NPC:
	for n in director.npcs:
		if n.special == sp:
			return n
	return null

func _face(e: NPC) -> void:
	player.face_2d(e.pos2d() - player.pos2d())

func _los(a: Vector2, b: Vector2) -> int:
	return 1 if (director.layout == null or director.layout.los(a, b)) else 0

func _count(sp: String) -> int:
	var c := 0
	for n in director.npcs:
		if is_instance_valid(n) and n.special == sp and n.is_alive():
			c += 1
	return c

func _objectives() -> void:
	var obj := director.get_objectives()
	if obj.is_empty():
		log_line("  (keine Ziele)")
	for o in obj:
		log_line("  Ziel [%s] %s: %s | Wegpunkt: %s%s" % ["Haupt" if o.main else "Neben", o.title, o.text,
			o.wp_label if o.waypoint else "-", " (ueber Tuer)" if o.via_door else ""])

## Gleicher Ausgangszustand wie im UE-Lauf vor Parade und Block: die Spielfigur steht frei,
## der Gegner holt gerade nicht von sich aus zum Schlag aus (sonst entscheidet der Bildtakt).
func _steady(e: NPC) -> void:
	player.stagger_t = 0.0
	player.attack_anim_t = 0.0
	player.guard_broken_t = 0.0
	player.stamina = maxf(player.stamina, player.max_stamina) if _stage == 24 else player.stamina
	game.campaign.health = 100.0 if _stage == 24 else game.campaign.health
	e.wind_up_t = 0.0
	e.attack_cd = maxf(e.attack_cd, 1.0)

func _night(n: int) -> void:
	game.campaign.night = n
	game.set_flag("reisen_frei")
	director.start_night()
	log_line("Nacht %d: Hauptmission '%s', Raum '%s', Banner '%s', Eintreiber da: %d" % [n, director.main_quest_id, director.current_room, director.banner_title, _count("eintreiber")])
	_objectives()

func _spawn_at_gruft(kind: String, n: String, sp: String, dx: float) -> void:
	director.apply_effect(NightDirector.make_effect("spawn", {"kind": kind, "name": n, "special": sp, "marker": "int_gruft", "dx": dx, "state": "alert"}))

func _tick() -> void:
	var g := game
	var p := player
	var d := director
	match _stage:
		0:
			if _t < 1.0:
				return
			g.new_campaign(BS.Imprint.HELFER, 1)
			d.start_night()
			p.apply_look()
			log_line("Neues Spiel: %s, Aussehen %d, Modell %s" % [g.campaign.player_name, g.campaign.appearance_preset, p.model_id()])
		1:
			if _t < 2.0:
				return
			log_line("Nacht 1 Start im Raum '%s' (erwartet room_gruft)" % d.current_room)
			_objectives()
			d.enter_portal(d.layout.find_portal("exit_gruft"))
		2:
			if _t < 3.0:
				return
			log_line("Nach dem Ausgang: Raum '%s' (erwartet leer)" % d.current_room)
			_spawn_at_gruft("bound", "Testgegner", "testfeind", -1.6)
		3, 4, 5:
			if _t < 3.6 + (_stage - 3) * 0.55:
				return
			var e := _find("testfeind")
			if e == null:
				log_line("FEHLER Testgegner nicht gefunden")
			else:
				_face(e)
				var before := e.health
				p.do_attack()
				log_line("Leichter Angriff: Kombo %d, Gegner %.0f -> %.0f, Abstand %.0f" % [p.get_combo(), before, e.health, e.pos2d().distance_to(p.pos2d())])
		6:
			if _t < 6.0:
				return
			p.stagger_t = 0.0
			p.attack_cd = 0.0
			p.stamina = p.max_stamina
			p.do_heavy()
			p.heavy_wind_t = minf(p.heavy_wind_t, 0.02)
		7:
			if _t < 7.0:
				return
			var e := _find("testfeind")
			if e != null:
				log_line("Nach schwerem Hieb: Zustand %d, Leben %.0f, besiegt-Zaehler %.0f" % [e.state, e.health, g.get_var("down_testfeind")])
			p.do_dodge()
			log_line("Ausweichen: unverwundbar=%d" % (1 if p.is_invulnerable() else 0))
		8:
			if _t < 8.0:
				return
			_night(2)
		9:
			if _t < 9.0:
				return
			g.set_flag("hinrich_bande")
			# Gebundene ohne Anlass: sehen die Waise, greifen nicht an; nach einem Treffer jagen sie (Fraktionsgroll)
			var b := d.spawn_npc({"kind": "bound", "name": "Testgebundener", "faction": "rat", "p": p.pos2d() + p.facing2d() * 250.0, "state": "patrol"})
			if b != null:
				var h0 := b.is_hostile_to_player()
				b.alert(p.global_position)
				var s0 := b.state
				b.take_hit(1.0, p.global_position, false)
				var h1 := b.is_hostile_to_player()
				log_line("Gebundener Nacht 2: feindlich=%d (0 erwartet), nach Alarm Zustand %d (nicht Alert %d), nach Treffer feindlich=%d (1 erwartet), Groll Rat=%d" % [
					1 if h0 else 0, s0, BS.NPCState.ALERT, 1 if h1 else 0, 1 if d.has_faction_grudge(BS.Faction.RAT) else 0])
				d.clear_faction_grudge(BS.Faction.RAT)
				d.remove_npc(b)
		10:
			if _t < 10.0:
				return
			log_line("Schenke: %d Eintreiber erschienen" % _count("eintreiber"))
			for n in d.npcs.duplicate():
				if is_instance_valid(n) and n.special == "eintreiber":
					n.take_hit(999.0, n.global_position + Vector3(0, 0, -1))
		11:
			if _t < 11.0:
				return
			log_line("Eintreiber am Boden: %.0f" % g.get_var("down_eintreiber"))
			_objectives()
			var roles := {}
			var order: Array[String] = []
			var first: NPC = null
			for n in d.npcs:
				if is_instance_valid(n) and d.can_talk_to(n):
					var r := d.dialog_for(n)
					if not roles.has(r):
						order.append(r)
					roles[r] = int(roles.get(r, 0)) + 1
					if first == null and n.kind == BS.NPCKind.PEDESTRIAN:
						first = n
			var rs := ""
			for r in order:
				rs += "%s=%d " % [r, roles[r]]
			log_line("Ansprechbar: %s| Wegweiser-Modus %d | Ort '%s'" % [rs, g.campaign.waypoint_mode, d.area_name()])
			var cl := d.city_life
			if cl != null:
				log_line("Stadtleben: %d Requisiten, %d Staende, %d Gruppen, Menge %d, Kutschen %d, Saetze %d" % [cl.dressing.prop_count, cl.extras_stalls, cl.groups.size(), cl.crowd.size(), cl.carriages.size(), d.speech.size()])
			else:
				log_line("FEHLER kein Stadtleben")
			if first != null:
				d.talk_to(first)
				var id := d.active_dialog_id()
				d.choose_dialog_option(0)
				log_line("Gespraech mit %s (%s, Absicht '%s'): Geruecht '%s', Notizen %d" % [first.npc_name, id, first.intent, d.rumor_text, g.campaign.notes.size()])
				d.close_dialog()
		12:
			if _t < 12.0:
				return
			# Stadtleben auf dem Markt: Menge, Gespraeche, Kutschen
			var mp := Vector2(2000.0, 4000.0)
			if d.layout.inside_solid(mp, 60.0):
				mp = Vector2(-2200.0, 2000.0)
			p.place_at(mp, 0.0)
		13:
			if _t < 15.0:
				return
			log_line("Markt nach 3 s: Menge %d, Kutschen %d, Saetze %d, Ort '%s'" % [d.city_life.crowd.size(), d.city_life.carriages.size(), d.speech.size(), d.area_name()])
			for sp in d.speech:
				log_line("  sagt: %s" % sp.text)
		14:
			if _t < 15.5:
				return
			d.game_minute = 23.0 * 60.0 + 20.0
			d.city_life.test_mugging()
			p.place_at(Vector2(-4500.0, -2000.0), 90.0)
		15:
			if _t < 19.0:
				return
			for n in d.npcs.duplicate():
				if is_instance_valid(n) and n.special == "strauchdieb" and n.is_alive():
					n.take_hit(999.0, n.global_position, false)
			log_line("23:20 Rundgang: Menge %d (Soll klein), Kutschen %d, Ueberfaelle %d, Licht %.2f, Feinde wach %d" % [d.city_life.crowd.size(), d.city_life.carriages.size(), d.city_life.muggings, d.light_at_2d(p.pos2d()), _count("strauchdieb")])
			p.place_at(Vector2(1500.0, -9000.0), 0.0)
		16:
			if _t < 21.0:
				return
			_night(3)
		17:
			if _t < 22.0:
				return
			d.game_minute = 23.0 * 60.0 + 31.0
		18:
			if _t < 23.0:
				return
			if d.active_dialog != null:
				d.close_dialog()
			log_line("Gericht: Flag gericht_tagt=%d, Kroll da=%d" % [1 if g.has_flag("gericht_tagt") else 0, 1 if _find("gericht_kroll") != null else 0])
			_objectives()
			var pt := d.layout.find_portal("ballhof")
			if not pt.is_empty():
				log_line("Ballhof-Tuer offen: %d" % (1 if d.can_use_portal(pt) else 0))
				d.enter_portal(pt)
		19:
			if _t < 24.0:
				return
			log_line("Im Ballhof: Raum '%s'" % d.current_room)
			var mk := d.layout.find_marker("ballhof_anklagebank")
			if not mk.is_empty():
				p.place_at(mk.p, 0.0)
		20:
			if _t < 25.5:
				return
			log_line("Dialog offen: '%s'" % (d.active_dialog_id() if d.active_dialog != null else "-"))
			if d.active_dialog != null:
				d.close_dialog()
			_night(4)
		21:
			if _t < 26.5:
				return
			_night(5)
		22:
			if _t < 27.5:
				return
			var wi := d.find_interactable("weapon_stockdegen_gruft")
			if wi != null:
				d.on_interact(wi)
			log_line("Waffe in der Gruft: %s, aufgehoben=%d, gefuehrt '%s'" % ["da" if wi != null else "FEHLT", 1 if g.campaign.weapons.has("stockdegen") else 0, g.campaign.weapon])
			for w in Weapons.all():
				if w.id != Weapons.PISTOL_ID and not g.campaign.weapons.has(w.id):
					g.campaign.weapons.append(w.id)
			g.campaign.pistol = true
			g.campaign.pistol_loaded = true
			g.campaign.bullets = 2
			_spawn_at_gruft("bound", "Testgegner 2", "testfeind2", -1.6)
		23:
			if _t < 28.3:
				return
			var e := _find("testfeind2")
			if e == null:
				log_line("FEHLER Testgegner 2 fehlt")
			else:
				# Freie Richtung waehlen, falls vor der Figur eine Wand steht
				for turn in [0.0, 90.0, 180.0, 270.0, 45.0, 135.0, 225.0, 315.0]:
					var y := deg_to_rad(p.yaw_ue() + turn)
					if _los(p.pos2d(), p.pos2d() + Vector2(cos(y), sin(y)) * 200.0) == 1:
						p.set_yaw_ue(p.yaw_ue() + turn)
						break
				var pp := p.pos2d() + p.facing2d() * 150.0
				e.global_position = WorldLayout.to_3d(pp, p.global_position.y * 100.0)
				# Wie im UE-Lauf: der Gegner steht vor der Spielfigur und blickt von ihr weg
				e.set_yaw_ue(p.yaw_ue())
				p.equip_weapon("saebel", false)
				p.stamina = p.max_stamina
				_face(e)
				var before := e.health
				p.do_attack()
				log_line("Saebel: Gegner %.0f -> %.0f, blutet=%d, Ausdauer %.0f, Deckung=%d, Abstand %.0f, Zustand %d, Sicht %d, Kombo %d" % [
					before, e.health, 1 if e.is_bleeding() else 0, p.stamina, 1 if e.is_guarding() else 0,
					e.pos2d().distance_to(p.pos2d()), e.state, _los(p.pos2d(), e.pos2d()), p.get_combo()])
		24:
			if _t < 29.0:
				return
			var e := _find("testfeind2")
			if e != null:
				_steady(e)
				_face(e)
				p.release_block()
				p.block_release_t = 5.0
				p.press_block()
				var h0 := g.campaign.health
				var r := p.receive_melee(10.0, e, false)
				log_line("Parade: Ergebnis %d (2 erwartet), Gegner taumelt=%d, Vitalitaet %.0f -> %.0f" % [r, 1 if e.is_staggered() else 0, h0, g.campaign.health])
		25:
			if _t < 30.0:
				return
			var e := _find("testfeind2")
			if e != null:
				_steady(e)
				_face(e)
				var s0 := p.stamina
				var r1 := p.receive_melee(10.0, e, false)
				var r2 := p.receive_melee(10.0, e, true)
				log_line("Block: %d (1 erwartet), Wuchtschlag: %d (0 erwartet), Ausdauer %.0f -> %.0f, blockt=%d" % [r1, r2, s0, p.stamina, 1 if p.is_blocking() else 0])
				p.release_block()
				g.campaign.health = 100.0
		26:
			if _t < 31.0:
				return
			var e := _find("testfeind2")
			if e != null:
				p.equip_weapon("totschlaeger", false)
				e.take_hit(999.0, p.global_position, false)
				var s1 := e.state
				e.take_hit(50.0, p.global_position, false)
				log_line("Totschlaeger: Zustand %d -> %d (bewusstlos, nicht tot: %d)" % [s1, e.state, 1 if e.state == BS.NPCState.STUNNED else 0])
			_spawn_at_gruft("watchman", "Testwache", "testfeind3", -3.0)
		27:
			if _t < 31.6:
				return
			var e := _find("testfeind3")
			if e == null:
				log_line("FEHLER Testwache fehlt")
			else:
				for off: Vector2 in [Vector2(450, 0), Vector2(-450, 0), Vector2(0, 450), Vector2(0, -450), Vector2(250, 0)]:
					var pp := p.pos2d() + off
					if _los(p.pos2d(), pp) == 1:
						e.global_position = WorldLayout.to_3d(pp, p.global_position.y * 100.0)
						break
				_face(e)
				p.toggle_lock()
				var before := e.health
				var sch0 := g.current_schleier()
				p.rng.seed = PISTOL_SEED
				p.fire_pistol()
				log_line("Pistole: Abstand %.0f, Sicht %d, Zustand %d, Ziel erfasst=%d, Gegner %.0f -> %.0f, geladen=%d, Schleier %.0f -> %.0f" % [
					e.pos2d().distance_to(p.pos2d()), _los(p.pos2d(), e.pos2d()), e.state, 1 if p.get_lock_target() == e else 0,
					before, e.health, 1 if g.campaign.pistol_loaded else 0, sch0, g.current_schleier()])
		28:
			if _t < 32.4:
				return
			p.fire_pistol()
			log_line("Nachladen begonnen: %d" % (1 if p.is_reloading() else 0))
		29:
			if _t < 36.0:
				return
			log_line("Nach dem Laden: geladen=%d, Kugeln %d" % [1 if g.campaign.pistol_loaded else 0, g.campaign.bullets])
		30:
			if _t < 36.5:
				return
			log_line("ENDE")
			Engine.time_scale = 1.0
			get_tree().quit()
		_:
			return
	_stage += 1
