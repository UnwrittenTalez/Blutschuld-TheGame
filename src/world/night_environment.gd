class_name NightEnvironment
extends Node3D
## Oktobernacht: Mond, Himmel, volumetrischer Bodennebel, Regen (Portierung von ABSEnvironment, ohne Tageslauf).

var environment: Environment
var moon: DirectionalLight3D
var rain: GPUParticles3D

func _ready() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.022, 0.045)
	sky_mat.sky_horizon_color = Color(0.09, 0.1, 0.14)
	sky_mat.ground_horizon_color = Color(0.07, 0.075, 0.1)
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.012)
	sky_mat.sun_angle_max = 3.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.42, 0.47, 0.62)
	e.ambient_light_energy = 1.25
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.35
	e.glow_enabled = true
	e.glow_intensity = 0.5
	e.glow_bloom = 0.05
	e.ssao_enabled = true
	e.ssr_enabled = true
	e.fog_enabled = true
	e.fog_light_color = Color(0.06, 0.075, 0.11)
	e.fog_density = 0.0009
	e.fog_sky_affect = 0.3
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.012
	e.volumetric_fog_albedo = Color8(214, 210, 200)
	e.volumetric_fog_anisotropy = 0.6
	e.volumetric_fog_length = 90.0
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.85
	environment = e
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.68, 1.0)
	moon.light_energy = 0.9
	# sonst steht in jeder Pfuetze eine gleissende Scheibe
	moon.light_specular = 0.25
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 220.0
	# wie UE: Neigung -38 Grad, Gier 215 Grad (Licht faellt nach Suedsuedwest)
	var yaw := deg_to_rad(215.0)
	var dir := Vector3(sin(yaw) * cos(deg_to_rad(38.0)), -sin(deg_to_rad(38.0)), -cos(yaw) * cos(deg_to_rad(38.0)))
	moon.basis = Basis.looking_at(dir, Vector3.UP)
	add_child(moon)
	_make_rain()

func _make_rain() -> void:
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(18, 0.5, 18)
	mat.direction = Vector3(0.05, -1, 0)
	mat.spread = 1.5
	mat.initial_velocity_min = 11.0
	mat.initial_velocity_max = 14.0
	mat.gravity = Vector3(0, -2, 0)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.006, 0.34)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.55, 0.62, 0.75, 0.22)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	# Tropfen direkt vor der Linse wuerden als dicke weisse Balken erscheinen
	dm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	dm.distance_fade_min_distance = 1.5
	dm.distance_fade_max_distance = 4.5
	drop.material = dm
	rain = GPUParticles3D.new()
	rain.amount = 5000
	rain.lifetime = 1.1
	rain.preprocess = 1.1
	rain.process_material = mat
	rain.draw_pass_1 = drop
	rain.visibility_aabb = AABB(Vector3(-25, -20, -25), Vector3(50, 25, 50))
	add_child(rain)

## Innenraum: kein Regen (UE ABSEnvironment::SetIndoor).
func set_indoor(on: bool) -> void:
	if rain != null:
		rain.visible = not on
		rain.emitting = not on

func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam and rain:
		rain.global_position = cam.global_position + Vector3(0, 9, 0)
