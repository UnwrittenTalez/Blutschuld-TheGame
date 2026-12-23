class_name Carriage
extends Node3D
## Droschke oder Fuhrwerk mit Pferd (Port von UE ABSCarriage): faehrt das Wegenetz ab, haelt vor
## Fussgaengern, ruft die Spielfigur aus dem Weg. Geparkte Wagen stehen, das Pferd nickt.
## Grundformen, bis eigene Modelle da sind. Vorn ist -Z (wie bei den Figuren).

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
var _head: Node3D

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

## Kasten in UE-Achsen (vorn, rechts, oben) in cm.
func _box(f: float, r: float, up: float, size: Vector3, color: Color, parent: Node3D = self, glow: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size.y, size.z, size.x) * 0.01
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	bm.material = m
	mi.mesh = bm
	mi.position = Vector3(r, up, -f) * 0.01
	mi.visibility_range_end = 120.0
	parent.add_child(mi)
	return mi

func _build() -> void:
	var hide_col: Color = [Color8(70, 46, 30), Color8(40, 30, 24), Color8(120, 110, 100), Color8(22, 20, 20)][variant % 4]
	var wood := Color8(70, 48, 30)
	var black := Color8(16, 16, 18)
	# Pferd vorn
	_box(220, 0, 125, Vector3(170, 60, 75), hide_col)
	_head = Node3D.new()
	_head.position = Vector3(0, 1.5, -2.95)
	add_child(_head)
	_box(15, 0, 20, Vector3(70, 30, 36), hide_col, _head)
	for i in 4:
		_box(155.0 + 130.0 * float(i / 2), -22.0 + 44.0 * float(i % 2), 45, Vector3(14, 14, 90), hide_col)
	for s in [-1.0, 1.0]:
		_box(170, 34.0 * s, 105, Vector3(200, 5, 5), wood)
	if variant == 2:
		_box(-20, 0, 95, Vector3(260, 140, 10), wood)
		for s in [-1.0, 1.0]:
			_box(-20, 72.0 * s, 125, Vector3(260, 6, 50), wood)
		for b in 3:
			_box(-90.0 + b * 70.0, 30.0 if b % 2 == 1 else -30.0, 145, Vector3(55, 55, 80), wood)
	else:
		_box(-30, 0, 160, Vector3(190, 130, 140), black)
		_box(-30, 0, 236, Vector3(205, 140, 10), black)
		for s in [-1.0, 1.0]:
			_box(-30, 66.0 * s, 175, Vector3(60, 2, 45), Color(1.0, 0.7, 0.35), self, 0.6 if variant == 0 else 0.0)
	# Kutschbock, Kutscher, Laterne
	_box(85, 0, 170, Vector3(50, 110, 10), wood)
	_box(85, 0, 210, Vector3(36, 40, 70), Color8(36, 38, 44))
	_box(85, 0, 258, Vector3(20, 20, 24), Color8(220, 180, 160))
	_box(85, 0, 280, Vector3(22, 22, 26), black)
	_box(100, 62, 215, Vector3(12, 12, 18), Color(1.0, 0.62, 0.28), self, 4.0)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.62, 2.1, -1.1)
	lamp.light_color = Color(1.0, 0.66, 0.36)
	lamp.light_energy = 0.9
	lamp.omni_range = 7.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 30.0
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	# Raeder
	for w in 4:
		var back := w >= 2
		var d := 1.2 if back else 0.85
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = d * 0.5
		cyl.bottom_radius = d * 0.5
		cyl.height = 0.06
		cyl.radial_segments = 10
		var m := StandardMaterial3D.new()
		m.albedo_color = Color8(30, 30, 32)
		cyl.material = m
		mi.mesh = cyl
		mi.rotation.z = PI * 0.5
		mi.position = Vector3(-0.78 if w % 2 == 1 else 0.78, d * 0.5, 0.9 if back else -0.4)
		mi.visibility_range_end = 120.0
		add_child(mi)
		_wheels.append(mi)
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
		_phase += dt
		_head.rotation.x = deg_to_rad(-4.0 + sin(_phase * 0.9 + variant) * 6.0)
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
		_wheels[i].rotation = Vector3(-_phase / (PI * d) * TAU, 0, PI * 0.5)
	_head.rotation.x = deg_to_rad(sin(_phase * 0.035) * 5.0 * clampf(speed / 300.0, 0.0, 1.0))

## Steht q im Weg eines Wagens bei p mit Blickrichtung fwd? (bis 5,2 m, enger Kegel)
static func is_ahead(p: Vector2, fwd: Vector2, q: Vector2) -> bool:
	var r := q - p
	var d := r.length()
	return d < 520.0 and d > 1.0 and fwd.dot(r / d) > 0.75
