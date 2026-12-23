class_name CombatHud
extends CanvasLayer
## Vorlaeufige Anzeige (Phase 2/3): Werte, Uhr, Ort, Ziele mit Wegpunkt, Banner, Hinweise [E]/[LEER],
## Meldungen, schwebende Texte, Dialogfenster (Tasten 1-9) sowie Nachtende und Tag (Enter).
## Das HUD zeigt nur an und gibt Wahl/Weiter als Befehl an den NightDirector.
## Das vollstaendige HUD (Kompass, Karte, Journal) ist Phase 5 (UE UI/BSHUD).

var player: PlayerCharacter
var director: NightDirector
var game: GameState
var _status: Label
var _toast: Label
var _toast_t := 0.0
var _floats: Array[Dictionary] = []
var _float_layer: Control
var _right: Label
var _banner: Label
var _prompt: Label
var _panel: PanelContainer
var _panel_text: Label

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l

func _ready() -> void:
	_status = Label.new()
	_status.position = Vector2(18, 14)
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 5)
	add_child(_status)
	_toast = Label.new()
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = -500
	_toast.offset_right = 500
	_toast.offset_top = -110
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	add_child(_toast)
	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_float_layer)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_right = _label(16)
	_right.anchor_left = 1.0
	_right.anchor_right = 1.0
	_right.offset_left = -560
	_right.offset_right = -18
	_right.offset_top = 14
	_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_banner = _label(44)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.offset_left = -600
	_banner.offset_right = 600
	_banner.offset_top = 140
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt = _label(18)
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.offset_top = -170
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -520
	_panel.offset_right = 520
	_panel.offset_top = -420
	_panel.offset_bottom = -200
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.03, 0.88)
	sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel_text = Label.new()
	_panel_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_text.add_theme_font_size_override("font_size", 18)
	_panel.add_child(_panel_text)
	add_child(_panel)
	if director != null:
		director.toast_shown.connect(_on_toast)
		director.float_text_shown.connect(_on_float)

func _on_toast(text: String, color: Color, seconds: float) -> void:
	_toast.text = text
	_toast.modulate = color
	_toast_t = seconds

func _on_float(pos: Vector3, text: String, color: Color, seconds: float) -> void:
	var l := Label.new()
	l.text = text
	l.modulate = color
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	_float_layer.add_child(l)
	_floats.append({"label": l, "pos": pos, "t": seconds, "len": seconds})

## Dialogwahl (1-9) und Weiter (Enter) als Befehle an den Direktor.
func _unhandled_input(event: InputEvent) -> void:
	if director == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode
	if director.active_dialog != null:
		if k >= KEY_1 and k <= KEY_9:
			director.choose_dialog_option(k - KEY_1)
			get_viewport().set_input_as_handled()
		elif k == KEY_ESCAPE:
			director.choose_dialog_option(-1)
			get_viewport().set_input_as_handled()
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		if director.phase == BS.Phase.END:
			if director.ending == BS.Ending.WIN:
				director.enter_day()
			else:
				director.restart_night()
			get_viewport().set_input_as_handled()
		elif director.phase == BS.Phase.DAY:
			director.start_next_night()
			get_viewport().set_input_as_handled()

func _update_director_ui() -> void:
	if director == null or game == null:
		return
	var lines := PackedStringArray()
	lines.append("NACHT %d  ·  %s  ·  Schleier %d" % [game.campaign.night, GameData.format_time(director.game_minute), roundi(game.current_schleier())])
	var area := director.area_name()
	if area != "":
		lines.append(area)
	if director.warning != "":
		lines.append(director.warning)
	for o in director.get_objectives():
		var wp := ""
		if o.waypoint and player != null:
			wp = "  → %s (%d m)" % [o.wp_label, roundi(player.pos2d().distance_to(o.wp) / 100.0)]
		lines.append("%s %s\n%s%s" % ["◆" if o.main else "◇", o.title, o.text, wp])
	if director.main_quest_id.is_empty():
		lines.append(NightDirector.FREE_NIGHT)
	_right.text = "\n".join(lines)
	_banner.visible = director.banner_t < director.banner_l
	_banner.text = "%s\n%s" % [director.banner_title, director.banner_sub]
	_banner.add_theme_font_size_override("font_size", 40)
	var prompt := ""
	if player != null and director.phase == BS.Phase.PLAY and director.active_dialog == null:
		prompt = player.bite_prompt()
		var ip := player.interact_prompt()
		if ip != "":
			prompt = ip if prompt == "" else prompt + "\n" + ip
	elif director.phase == BS.Phase.KISS:
		prompt = "KUSS  %d %%   ·   [LEER] loslassen" % roundi(clampf(director.kiss_p, 0.0, 1.0) * 100.0)
	_prompt.text = prompt
	_panel.visible = true
	if director.active_dialog != null:
		var n := director.current_dialog_node()
		var t := ""
		if n != null:
			t = "%s\n%s\n" % [director.personalize(n.speaker).to_upper(), director.personalize(n.text)]
			var i := 1
			for o in director.visible_dialog_options():
				t += "\n[%d] %s" % [i, director.personalize(o.text)]
				i += 1
		_panel_text.text = t
	elif director.phase == BS.Phase.END:
		_panel_text.text = "%s\n\n%s\n\n[Enter] %s" % [director.end_title, director.end_text, "Tag" if director.ending == BS.Ending.WIN else "Nacht neu beginnen"]
	elif director.phase == BS.Phase.DAY:
		var dr := game.data.dream(director.day_dream) if director.day_dream != "" else null
		var t2 := "TAG  ·  Du schläfst."
		if dr != null:
			t2 += "\n\n%s\n%s" % [dr.title, dr.text]
		_panel_text.text = t2 + "\n\n[Enter] Nächste Nacht"
	else:
		_panel.visible = false

func _process(dt: float) -> void:
	_update_director_ui()
	_toast_t -= dt
	_toast.visible = _toast_t > 0.0
	if player != null and game != null:
		var c := game.campaign
		var w := player.cur_weapon()
		var pistol := ""
		if c.pistol:
			pistol = "  ·  Pistole %s, %d Kugeln" % ["geladen" if c.pistol_loaded else ("lädt %d %%" % roundi(player.reload_k() * 100.0) if player.is_reloading() else "leer"), c.bullets]
		_status.text = "%s\nBLUT %d  ·  %s\nVITALITÄT %d\nAUSDAUER %s\nWaffe: %s%s\nKombo %d%s%s" % [
			c.player_name, roundi(c.blood), GameData.hunger_name(game.hunger_stage()), roundi(c.health),
			_bar(player.stamina_k()), w.name, pistol, player.get_combo(),
			"  ·  DECKUNG" if player.is_blocking() else "", "  ·  KONTER" if player.has_counter() else ""]
	var cam := get_viewport().get_camera_3d()
	for i in range(_floats.size() - 1, -1, -1):
		var f := _floats[i]
		f.t -= dt
		var l: Label = f.label
		if f.t <= 0.0 or cam == null:
			l.queue_free()
			_floats.remove_at(i)
			continue
		var rise: float = (1.0 - f.t / f.len) * 0.6
		var p: Vector3 = f.pos + Vector3(0, rise, 0)
		l.visible = not cam.is_position_behind(p)
		l.position = cam.unproject_position(p) - l.size * 0.5
		l.modulate.a = clampf(f.t / 0.3, 0.0, 1.0)

static func _bar(k: float) -> String:
	var n := roundi(k * 20.0)
	return "█".repeat(n) + "░".repeat(20 - n)
