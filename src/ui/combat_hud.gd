class_name CombatHud
extends CanvasLayer
## Vorlaeufige Anzeige fuer Phase 2: Werte der Spielfigur, Meldungen, schwebende Kampftexte.
## Das vollstaendige HUD (Kompass, Karte, Journal) ist Phase 5 (UE UI/BSHUD).

var player: PlayerCharacter
var director: NightDirector
var game: GameState
var _status: Label
var _toast: Label
var _toast_t := 0.0
var _floats: Array[Dictionary] = []
var _float_layer: Control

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

func _process(dt: float) -> void:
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
