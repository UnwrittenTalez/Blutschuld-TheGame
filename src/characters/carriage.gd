class_name Carriage
extends Node3D
## Droschke oder Fuhrwerk mit Pferd (Port von UE ABSCarriage): faehrt das Wegenetz ab, haelt vor
## Fussgaengern, ruft die Spielfigur aus dem Weg. Geparkte Wagen stehen, das Pferd nickt.
## Vorn ist -Z (wie bei den Figuren).

const SHOUTS_KEY := "carriage_shouts"

var director: NightDirector
var shouts: Array = []
var parked := false
var variant := 0
var node := -1
var prev := -1
var next := -1
var speed := 0.0
## Blickrichtung in UE-Grad (0 = Norden).
var yaw := 0.0
var _phase := 0.0
var _shout_t := 0.0
var _wheels: Array[Node3D] = []
var _horse: AnimalBody

## Grundriss-Position (cm).
func pos2d() -> Vector2:
	return Vector2(-global_position.z, global_position.x) * 100.0

## Am Stand abstellen.
func park(p: Vector2, yaw_deg: float, v: int) -> void:
	parked = true
	variant = v
	yaw = yaw_deg
	_build()
	_apply(p)

## Auf dem Wegenetz losfahren.
func drive(p: Vector2, start_node: int, v: int) -> void:
	node = start_node
	variant = v
	_build()
	_apply(p)
	_pick_next()

func _apply(p: Vector2) -> void:
	position = WorldLayout.to_3d(p)
	rotation.y = -deg_to_rad(yaw)

## Erzeugtes Modellteil (tools/asset-pipeline/wagen.py) mit Lack- und Holzfarbe.
func _model(model: String, lacquer: Color) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate()
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = FigureBody._shared_material()
		mi.set_instance_shader_parameter("coat_color", lacquer)
		mi.set_instance_shader_parameter("pants_color", Color8(92, 64, 40))
		mi.visibility_range_end = 120.0
	add_child(node)
	return node

func _build() -> void:
	var lacquer: Color = [Color8(28, 40, 34), Color8(58, 22, 22), Color8(70, 48, 30), Color8(22, 22, 28)][variant % 4]
	_model("fuhrwerk" if variant % 4 == 2 else "droschke", lacquer)
	# Pferd vorn
	_horse = AnimalBody.new()
	add_child(_horse)
	_horse.harnessed = true
	_horse.setup(BS.Animal.PFERD, variant * 13 + 5)
	_horse.position = Vector3(0, 0, -2.25)
	# Kutscher auf dem Bock
	var driver := FigureBody.new()
	driver.sitting = true
	add_child(driver)
	var look := FigureBody.npc_look(BS.NPCKind.PEDESTRIAN, false, variant * 31 + 11)
	driver.setup(Color8(36, 38, 44), look["pants"], look["skin"], look["hair"], look["accent"])
	driver.set_part_visible("hut", true)
	driver.position = Vector3(0, 1.24, -0.80)
	driver.pose_sit.call_deferred()
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.66, 1.7, -0.86) if variant % 4 == 2 else Vector3(0.86, 1.75, -0.55)
	lamp.light_color = Color(1.0, 0.66, 0.36)
	lamp.light_energy = 0.9
	lamp.omni_range = 7.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	# Raeder: hinten groesser
	for w in 4:
		var back := w >= 2
		var d := 1.2 if back else 0.85
		var wheel := _model("rad", lacquer)
		wheel.scale = Vector3.ONE * d
		wheel.position = Vector3(-0.78 if w % 2 == 1 else 0.78, d * 0.5, 0.95 if back else -0.62)
		_wheels.append(wheel)
	# Kollision: Wagenkasten und Pferd
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	for def: Array in [[Vector3(1.4, 1.5, 2.2), Vector3(0, 1.3, 0.3)], [Vector3(0.64, 0.8, 1.8), Vector3(0, 1.25, -2.2)]]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = def[0]
		cs.shape = shape
		cs.position = def[1]
		body.add_child(cs)
	add_child(body)

func _pick_next() -> void:
	var l := director.layout if director != null else null
	if l == null or node < 0 or node >= l.adj.size() or l.adj[node].is_empty():
		next = -1
		return
	# Nicht umkehren, keine Innenraeume, nicht durch Haeuser
	var ok: Array[int] = []
	for c in l.adj[node]:
		if c != prev and l.room_at(l.nodes[c]) == null and l.los(l.nodes[node], l.nodes[c], 90.0):
			ok.append(c)
	if ok.is_empty():
		for c in l.adj[node]:
			if l.room_at(l.nodes[c]) == null:
				ok.append(c)
	next = ok[director.rng.randi_range(0, ok.size() - 1)] if not ok.is_empty() else -1

func _physics_process(dt: float) -> void:
	if director == null or director.layout == null or director.phase != BS.Phase.PLAY:
		return
	var l := director.layout
	_shout_t -= dt
	if parked:
		return
	if next < 0 or next >= l.nodes.size():
		_pick_next()
		if next < 0:
			return
	var p := pos2d()
	var to := l.nodes[next] - p
	if to.length() < 80.0:
		prev = node
		node = next
		_pick_next()
		return
	to = to.normalized()
	# Vor Fussgaengern und der Spielfigur halten
	var fwd := Vector2(cos(deg_to_rad(yaw)), sin(deg_to_rad(yaw)))
	var blocked := false
	var player := director.player
	if player != null and is_ahead(p, fwd, player.pos2d()):
		blocked = true
		if _shout_t <= 0.0 and not shouts.is_empty() and player.pos2d().distance_to(p) < 450.0:
			_shout_t = 6.0
			director.say(self, shouts[director.rng.randi_range(0, shouts.size() - 1)], 2.5)
	if not blocked:
		for n in director.npcs:
			if is_instance_valid(n) and n.is_alive() and n.kind != BS.NPCKind.RAT and is_ahead(p, fwd, n.pos2d()):
				blocked = true
				break
	var want := 0.0 if blocked else 330.0
	speed += (want - speed) * clampf(dt * (4.0 if blocked else 1.2), 0.0, 1.0)
	var want_yaw := rad_to_deg(atan2(to.y, to.x))
	yaw += clampf(wrapf(want_yaw - yaw, -180.0, 180.0), -90.0 * dt, 90.0 * dt)
	_apply(p + Vector2(cos(deg_to_rad(yaw)), sin(deg_to_rad(yaw))) * speed * dt)
	_phase += speed * dt
	for i in _wheels.size():
		var d := 120.0 if i >= 2 else 85.0
		_wheels[i].rotation = Vector3(-_phase / (PI * d) * TAU, 0, 0)

## Steht q im Weg eines Wagens bei p mit Blickrichtung fwd? (bis 5,2 m, enger Kegel)
static func is_ahead(p: Vector2, fwd: Vector2, q: Vector2) -> bool:
	var r := q - p
	var d := r.length()
	return d < 520.0 and d > 1.0 and fwd.dot(r / d) > 0.75
