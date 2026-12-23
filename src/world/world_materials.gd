class_name WorldMaterials
extends RefCounted
## Materialien der Stadt: eigene Texturen (assets/textures) als welttriplanare ShaderMaterials.

const SURFACE := preload("res://assets/shaders/surface.gdshader")
const WINDOW := preload("res://assets/shaders/window.gdshader")
const PLAIN := preload("res://assets/shaders/spatial_prop_plain.gdshader")

## Name -> [Textursatz, Meter je Kachel, Naesse, Eigenfarbe, Rauheit, Metall]
const DEFS := {
	"plaster": ["Plaster", 3.0, 0.0, 0.3, 1.0, 0.0],
	"brick": ["Brick", 2.4, 0.15, 0.55, 1.0, 0.0],
	"ashlar": ["Ashlar", 3.0, 0.2, 0.4, 1.0, 0.0],
	"timber": ["Timber", 1.6, 0.1, 0.35, 1.0, 0.0],
	"planks": ["Planks", 1.6, 0.25, 0.4, 1.0, 0.0],
	"roof_tile": ["RoofTile", 2.2, 0.35, 0.45, 0.9, 0.0],
	"slate": ["Slate", 2.2, 0.35, 0.4, 0.8, 0.0],
	"cobble": ["Cobble", 2.6, 0.65, 0.4, 1.0, 0.0],
	"flags": ["Flagstone", 3.5, 0.6, 0.4, 1.0, 0.0],
	"dirt": ["Dirt", 3.5, 0.45, 0.7, 1.0, 0.0],
	"grass": ["Grass", 3.0, 0.3, 0.8, 1.0, 0.0],
	"leaves": ["Leaves", 2.5, 0.2, 0.9, 1.0, 0.0],
}

var _cache := {}

## Material zum Namen; neben DEFS gibt es "plain", "iron", "glass", "water" und "glow".
func get_material(key: String) -> Material:
	if not _cache.has(key):
		_cache[key] = _create(key)
	return _cache[key]

func _create(key: String) -> Material:
	if key.begins_with("art_"):
		# Gemaelde und Teppiche (tools/asset-pipeline/gemaelde.py)
		var a := StandardMaterial3D.new()
		a.albedo_texture = load("res://assets/textures/art/%s.png" % key.trim_prefix("art_"))
		a.roughness = 0.75
		a.cull_mode = BaseMaterial3D.CULL_DISABLED
		return a
	if key == "glow":
		var w := ShaderMaterial.new()
		w.shader = WINDOW
		return w
	if not DEFS.has(key) and (key == "glass" or key == "water"):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.08 if key == "glass" else 0.09
		m.metallic = 0.2 if key == "glass" else 0.35
		return m
	if not DEFS.has(key):
		var p := ShaderMaterial.new()
		p.shader = PLAIN
		var tex := NoiseTexture2D.new()
		tex.width = 256
		tex.height = 256
		tex.seamless = true
		var noise := FastNoiseLite.new()
		noise.frequency = 0.035
		noise.seed = 1843
		tex.noise = noise
		p.set_shader_parameter("noise_tex", tex)
		if key == "iron":
			p.set_shader_parameter("metallic", 0.7)
			p.set_shader_parameter("roughness", 0.45)
			p.set_shader_parameter("grain", 0.14)
		return p
	var d: Array = DEFS[key]
	var base := "res://assets/textures/T_BS_%s_" % d[0]
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	var albedo: Texture2D = load(base + "A.png")
	mat.set_shader_parameter("albedo_tex", albedo)
	mat.set_shader_parameter("normal_tex", load(base + "N.png"))
	mat.set_shader_parameter("orm_tex", load(base + "ORM.png"))
	mat.set_shader_parameter("tex_mean", _linear_mean(albedo))
	mat.set_shader_parameter("meters_per_tile", d[1])
	mat.set_shader_parameter("wetness", d[2])
	mat.set_shader_parameter("own_hue", d[3])
	mat.set_shader_parameter("roughness_scale", d[4])
	mat.set_shader_parameter("metallic", d[5])
	if key == "plaster":
		mat.set_shader_parameter("detail", 0.45)
	return mat

## Mittlere lineare Farbe einer Textur, damit die Instanzfarbe den Ton trifft.
static func _linear_mean(tex: Texture2D) -> Vector3:
	var img := tex.get_image()
	if img == null:
		return Vector3(0.25, 0.25, 0.25)
	if img.is_compressed():
		img.decompress()
	img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
	var sum := Vector3.ZERO
	for y in 16:
		for x in 16:
			var c := img.get_pixel(x, y).srgb_to_linear()
			sum += Vector3(c.r, c.g, c.b)
	return sum / 256.0
