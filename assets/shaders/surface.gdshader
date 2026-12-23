// Welttriplanare Oberflaeche fuer die instanzierten Bauteile: Instanzfarbe toent die Textur, Naesse glaettet.
shader_type spatial;

#include "res://assets/shaders/bevel.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tex_mean = vec3(1.0);
// 1 = Textur behaelt ihre Eigenfarbe, 0 = Instanzfarbe bestimmt den Ton (Textur nur Helligkeitsmuster)
uniform float own_hue = 0.35;
uniform float meters_per_tile = 2.0;
uniform float roughness_scale = 1.0;
// Kontrast des Texturmusters (1 = wie gemalt)
uniform float detail = 1.0;
uniform float metallic = 0.0;
uniform float wetness = 0.0;
uniform float normal_strength = 1.0;

varying vec3 w_pos;
varying vec3 w_normal;

void vertex() {
	#include "res://assets/shaders/bevel_vertex.gdshaderinc"
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

vec3 unpack(vec2 uv) {
	vec2 n = texture(normal_tex, uv).rg * 2.0 - 1.0;
	n *= normal_strength;
	return vec3(n, sqrt(max(0.0, 1.0 - dot(n, n))));
}

void fragment() {
	vec3 n = normalize(w_normal);
	vec3 bl = pow(abs(n), vec3(4.0));
	bl /= (bl.x + bl.y + bl.z);
	vec3 p = w_pos / meters_per_tile;
	vec2 ux = vec2(p.z * -sign(n.x), -p.y);
	vec2 uy = vec2(p.x, p.z * sign(n.y));
	vec2 uz = vec2(p.x * sign(n.z), -p.y);

	vec3 tex = texture(albedo_tex, ux).rgb * bl.x + texture(albedo_tex, uy).rgb * bl.y + texture(albedo_tex, uz).rgb * bl.z;
	vec3 rel = tex / max(tex_mean, vec3(0.02));
	float lum = dot(rel, vec3(0.2126, 0.7152, 0.0722));
	vec3 col = COLOR.rgb * mix(vec3(1.0), mix(vec3(lum), rel, own_hue), detail);
	vec3 orm = texture(orm_tex, ux).rgb * bl.x + texture(orm_tex, uy).rgb * bl.y + texture(orm_tex, uz).rgb * bl.z;

	// Whiteout-Mischung der drei Projektionen im Weltraum
	vec3 tx = unpack(ux);
	vec3 ty = unpack(uy);
	vec3 tz = unpack(uz);
	vec3 nx = vec3(tx.z * n.x, tx.y, -tx.x * sign(n.x));
	vec3 ny = vec3(ty.x, ty.z * n.y, -ty.y * sign(n.y));
	vec3 nz = vec3(tz.x * sign(n.z), tz.y, tz.z * n.z);
	vec3 wn = normalize(nx * bl.x + ny * bl.y + nz * bl.z);

	float flatness = clamp(n.y, 0.0, 1.0);
	float wet = wetness * mix(0.4, 1.0, flatness);
	ALBEDO = col * mix(1.0, 0.65, wet);
	ROUGHNESS = clamp(orm.g * roughness_scale * mix(1.0, 0.35, wet), 0.04, 1.0);
	AO = orm.r;
	METALLIC = metallic;
	SPECULAR = 0.4;
	NORMAL = bevel_normal(normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz), VIEW_MATRIX);
}
