// Blutschuld / Claude: einfarbige Bauteile (Moebel, Geraet, Eisen) mit Fase und leichter Koernung. Forward+, PC.
shader_type spatial;

#include "res://assets/shaders/bevel.gdshaderinc"

// Grundton fuer Teile ohne Instanzfarbe
uniform vec3 tint : source_color = vec3(1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
// Staerke der Helligkeitsschwankung
uniform float grain : hint_range(0.0, 0.5) = 0.22;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 p_world;
varying vec3 p_normal;

void vertex() {
	#include "res://assets/shaders/bevel_vertex.gdshaderinc"
	p_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 bl = pow(abs(normalize(p_normal)), vec3(4.0));
	bl /= (bl.x + bl.y + bl.z);
	// laenglich gestreckt, damit es an Maserung und Gewebe erinnert
	float n = texture(noise_tex, p_world.zy * vec2(2.6, 0.7)).r * bl.x + texture(noise_tex, p_world.xz * vec2(0.7, 2.6)).r * bl.y
		+ texture(noise_tex, p_world.xy * vec2(2.6, 0.7)).r * bl.z;
	ALBEDO = COLOR.rgb * tint * (1.0 + (n - 0.5) * 2.0 * grain);
	ROUGHNESS = clamp(roughness + (0.5 - n) * grain, 0.04, 1.0);
	METALLIC = metallic;
	NORMAL = bevel_normal(NORMAL, VIEW_MATRIX);
}
