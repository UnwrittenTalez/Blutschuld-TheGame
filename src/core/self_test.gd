class_name SelfTest
extends Node
## Nachbau des UE-Selbsttests (-BSSelfTest, BSNightDirector::TickSelfTest), Stand Phase 2:
## neues Spiel, leichte Kombo, schwerer Hieb, Ausweichen, Saebel/Blutung, Parade, Block, Wuchtschlag,
## Totschlaeger, Pistole und Nachladen. Schreibt dieselben SELFTEST-Zeilen wie UE.
## Naechte, Raeume, Quests und Stadtleben kommen mit Phase 3/4 dazu.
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

func _spawn(kind: BS.NPCKind, n: String, sp: String, dist_cm: float) -> NPC:
	var npc := NPC.new()
	npc.director = director
	npc.game = game
	npc.init_npc(kind, n, sp, BS.NPCState.ALERT)
	world_root.add_child(npc)
	var p := player.pos2d() + player.facing2d() * dist_cm
	npc.global_position = WorldLayout.to_3d(p, player.global_position.y * 100.0)
	npc.face_2d(player.pos2d() - p)
	director.register_npc(npc)
	return npc

func _face(e: NPC) -> void:
	player.face_2d(e.pos2d() - player.pos2d())

func _los(a: Vector2, b: Vector2) -> int:
	return 1 if (director.layout == null or director.layout.los(a, b)) else 0

func _tick() -> void:
	var g := game
	var p := player
	match _stage:
		0:
			if _t < 1.0:
				return
			g.new_campaign(BS.Imprint.HELFER, 1)
			director.phase = BS.Phase.PLAY
			p.apply_look()
			log_line("Neues Spiel: %s, Aussehen %d, Modell %s" % [g.campaign.player_name, g.campaign.appearance_preset, p.model_id()])
		1:
			if _t < 2.0:
				return
			log_line("Nacht 1 Start im Raum '' (Raeume folgen in Phase 4; UE erwartet room_gruft)")
		2:
			if _t < 3.0:
				return
			_spawn(BS.NPCKind.BOUND, "Testgegner", "testfeind", 160.0)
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
			# UE: Nacht 2 beginnt, die Figuren der Nacht verschwinden (Naechte 2-5 folgen in Phase 3)
			for n: NPC in director.npcs.duplicate():
				director.unregister_npc(n)
				n.queue_free()
			g.campaign.health = 100.0
		9:
			if _t < 27.5:
				return
			# UE: Naechte 2-5 (Phase 3). Danach Waffen: Stockdegen aufheben, alle anderen geben
			if not g.campaign.weapons.has("stockdegen"):
				g.campaign.weapons.append("stockdegen")
			p.equip_weapon("stockdegen", false)
			log_line("Waffe in der Gruft: (Aufheben folgt mit den Innenraeumen, Phase 4), aufgehoben=%d, gefuehrt '%s'" % [1 if g.campaign.weapons.has("stockdegen") else 0, g.campaign.weapon])
			for w in Weapons.all():
				if w.id != Weapons.PISTOL_ID and not g.campaign.weapons.has(w.id):
					g.campaign.weapons.append(w.id)
			g.campaign.pistol = true
			g.campaign.pistol_loaded = true
			g.campaign.bullets = 2
			g.campaign.health = 100.0
			_spawn(BS.NPCKind.BOUND, "Testgegner 2", "testfeind2", 600.0)
		10:
			if _t < 28.3:
				return
			var e := _find("testfeind2")
			if e == null:
				log_line("FEHLER Testgegner 2 fehlt")
			else:
				# Die Gruft der UE-Fassung ist frei; hier eine Richtung ohne Wand waehlen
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
		11:
			if _t < 29.0:
				return
			var e := _find("testfeind2")
			if e != null:
				_face(e)
				p.release_block()
				p.block_release_t = 5.0
				p.press_block()
				var h0 := g.campaign.health
				var r := p.receive_melee(10.0, e, false)
				log_line("Parade: Ergebnis %d (2 erwartet), Gegner taumelt=%d, Vitalitaet %.0f -> %.0f" % [r, 1 if e.is_staggered() else 0, h0, g.campaign.health])
		12:
			if _t < 30.0:
				return
			var e := _find("testfeind2")
			if e != null:
				_face(e)
				var s0 := p.stamina
				var r1 := p.receive_melee(10.0, e, false)
				var r2 := p.receive_melee(10.0, e, true)
				log_line("Block: %d (1 erwartet), Wuchtschlag: %d (0 erwartet), Ausdauer %.0f -> %.0f, blockt=%d" % [r1, r2, s0, p.stamina, 1 if p.is_blocking() else 0])
				p.release_block()
				g.campaign.health = 100.0
		13:
			if _t < 31.0:
				return
			var e := _find("testfeind2")
			if e != null:
				p.equip_weapon("totschlaeger", false)
				e.take_hit(999.0, p.global_position, false)
				var s1 := e.state
				e.take_hit(50.0, p.global_position, false)
				log_line("Totschlaeger: Zustand %d -> %d (bewusstlos, nicht tot: %d)" % [s1, e.state, 1 if e.state == BS.NPCState.STUNNED else 0])
			_spawn(BS.NPCKind.WATCHMAN, "Testwache", "testfeind3", 300.0)
		14:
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
		15:
			if _t < 32.4:
				return
			p.fire_pistol()
			log_line("Nachladen begonnen: %d" % (1 if p.is_reloading() else 0))
		16:
			if _t < 36.0:
				return
			log_line("Nach dem Laden: geladen=%d, Kugeln %d" % [1 if g.campaign.pistol_loaded else 0, g.campaign.bullets])
		17:
			if _t < 36.5:
				return
			log_line("ENDE")
			Engine.time_scale = 1.0
			get_tree().quit()
		_:
			return
	_stage += 1
