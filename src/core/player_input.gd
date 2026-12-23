class_name PlayerInput
extends Node
## Eingabe der Spielfigur (Port der Spiel-Tasten aus UE Core/BSPlayerController).
## Belegung wie UE: WASD/Pfeile, Maus schauen, Rad zoomen, Linksklick/Q leicht, Rechtsklick/R schwer,
## Alt/Daumentaste blocken, Umschalt ausweichen/rennen, Strg/C ducken, X Waffe, G Pistole,
## Mitte/T Ziel, E benutzen, Leertaste beissen (nochmal: loslassen), H Aderlassblut, 1-4 Gaben, V Kamera. Menues folgen in Phase 5.

## Grad Drehung je Pixel Mausbewegung.
const MOUSE_DEG_PER_PX := 0.15

## Aktion -> Tasten.
const KEYS := {
	"bs_forward": [KEY_W, KEY_UP], "bs_back": [KEY_S, KEY_DOWN], "bs_left": [KEY_A, KEY_LEFT], "bs_right": [KEY_D, KEY_RIGHT],
	"bs_attack": [KEY_Q], "bs_heavy": [KEY_R], "bs_block": [KEY_ALT], "bs_dodge": [KEY_SHIFT], "bs_sneak": [KEY_CTRL, KEY_C],
	"bs_weapon": [KEY_X], "bs_pistol": [KEY_G], "bs_lock": [KEY_T], "bs_interact": [KEY_E], "bs_bite": [KEY_SPACE],
	"bs_camera": [KEY_V], "bs_gift1": [KEY_1], "bs_gift2": [KEY_2], "bs_gift3": [KEY_3], "bs_gift4": [KEY_4],
	"bs_bloodbag": [KEY_H],
}
## Aktion -> Maustasten.
const MOUSE := {
	"bs_attack": [MOUSE_BUTTON_LEFT], "bs_heavy": [MOUSE_BUTTON_RIGHT], "bs_block": [MOUSE_BUTTON_XBUTTON1],
	"bs_weapon": [MOUSE_BUTTON_XBUTTON2], "bs_lock": [MOUSE_BUTTON_MIDDLE],
}

var player: PlayerCharacter

## Aktionen in der InputMap anlegen (einmalig, fehlende Tasten ergaenzen).
static func ensure_actions() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if not InputMap.action_get_events(action).is_empty():
			continue
		for code: int in KEYS[action]:
			var k := InputEventKey.new()
			k.physical_keycode = code as Key
			InputMap.action_add_event(action, k)
		for button: int in MOUSE.get(action, []):
			var mb := InputEventMouseButton.new()
			mb.button_index = button as MouseButton
			InputMap.action_add_event(action, mb)

func _ready() -> void:
	ensure_actions()

func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.input_look(event.relative * MOUSE_DEG_PER_PX)
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			player.input_zoom(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			player.input_zoom(-1.0)
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event.is_action_pressed("bs_attack"):
		player.do_attack()
	elif event.is_action_pressed("bs_heavy"):
		player.do_heavy()
	elif event.is_action_pressed("bs_block"):
		player.press_block()
	elif event.is_action_released("bs_block"):
		player.release_block()
	elif event.is_action_pressed("bs_dodge"):
		player.press_dodge()
	elif event.is_action_released("bs_dodge"):
		player.release_dodge()
	elif event.is_action_pressed("bs_sneak"):
		player.set_sneak(true)
	elif event.is_action_released("bs_sneak"):
		player.set_sneak(false)
	elif event.is_action_pressed("bs_weapon"):
		player.cycle_weapon()
	elif event.is_action_pressed("bs_pistol"):
		player.fire_pistol()
	elif event.is_action_pressed("bs_lock"):
		player.toggle_lock()
	elif event.is_action_pressed("bs_interact"):
		player.do_interact()
	elif event.is_action_pressed("bs_bite"):
		player.do_bite()
	elif event.is_action_pressed("bs_bloodbag"):
		player.drink_blood_bag()
	elif event.is_action_pressed("bs_camera"):
		player.toggle_camera_mode()
	else:
		for i in 4:
			if event.is_action_pressed("bs_gift%d" % (i + 1)):
				player.use_gift_slot(i)

func _process(_dt: float) -> void:
	if player == null:
		return
	var v := Vector2(Input.get_action_strength("bs_right") - Input.get_action_strength("bs_left"),
		Input.get_action_strength("bs_forward") - Input.get_action_strength("bs_back"))
	player.input_move(v.limit_length(1.0))
