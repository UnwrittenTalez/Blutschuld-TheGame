// Blutschuld / Claude: ein Material fuer alle erzeugten Figuren (Forward+, PC).
// UV2.x waehlt die Farbkennung (SLOTS in tools/asset-pipeline/figur.py), die Vertexfarbe schattiert,
// Farben und Verblassen kommen je Figur als instance uniforms. 5 Texturzugriffe je Pixel.
shader_type spatial;
render_mode cull_disabled;

group_uniforms figur;
instance uniform vec3 coat_color : source_color = vec3(0.17, 0.21, 0.27);
instance uniform vec3 pants_color : source_color = vec3(0.16, 0.15, 0.16);
// Gegen das blaue Nachtlicht: Stoffe leuchten sonst grellblau
uniform vec3 night_tone = vec3(1.0, 0.92, 0.76);
uniform float desaturate : hint_range(0.0, 1.0) = 0.34;
// Blaue Stoffe (Dienstjacke) zusaetzlich daempfen; Haut weniger entsaettigen, sonst wirkt sie grau
uniform float cool_mute : hint_range(0.0, 1.0) = 0.78;
uniform float skin_desaturate : hint_range(0.0, 1.0) = 0.12;
uniform vec3 skin_balance = vec3(0.6, 0.47, 0.4);
instance uniform vec3 skin_color : source_color = vec3(0.84, 0.69, 0.59);
instance uniform vec3 hair_color : source_color = vec3(0.2, 0.14, 0.1);
instance uniform vec3 accent_color : source_color = vec3(0.47, 0.05, 0.09);
instance uniform vec3 shirt_color : source_color = vec3(0.77, 0.75, 0.69);
instance uniform vec4 eye_glow : source_color = vec4(0.0);
instance uniform vec4 glow : source_color = vec4(0.0);
instance uniform float fade : hint_range(0.0, 1.0) = 1.0;

group_uniforms gesicht;
// Gemalte Karten (tools/asset-pipeline/gesicht.py): R dunkelt, G roetet, B = Haar, je vier Gesichter
uniform sampler2D face_m : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D face_f : hint_default_black, filter_linear_mipmap, repeat_enable;

group_uniforms gewebe;
uniform sampler2D weave : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
// tools/asset-pipeline/stoff.py: R Wolle, G Koeper, B Leinen, A Haarstraehnen
uniform sampler2D cloth : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

// Feste Farben (linear); die ersten sechs Kennungen mit 0 kommen aus den instance uniforms
const vec3 FIXED[12] = { vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0),
	vec3(0.022, 0.013, 0.009), vec3(0.60, 0.57, 0.53), vec3(0.028, 0.018, 0.013), vec3(0.45, 0.28, 0.08), vec3(0.36, 0.37, 0.40), vec3(1.0, 0.55, 0.2) };
const float ROUGH[12] = { 0.88, 0.88, 0.88, 0.62, 0.55, 0.65, 0.42, 0.25, 0.12, 0.32, 0.28, 0.6 };
const float BUMP[12] = { 0.55, 0.35, 0.55, 0.08, 0.5, 0.3, 0.25, 0.0, 0.0, 0.0, 0.0, 0.0 };
const float TILE[12] = { 9.0, 14.0, 9.0, 22.0, 18.0, 14.0, 6.0, 9.0, 9.0, 9.0, 9.0, 9.0 };

// Anteil je Kennung an den vier Kanaelen und Kachelung (UV in Metern)
const vec4 WEAVE_MIX[12] = { vec4(0.55, 0.0, 0.0, 0.0), vec4(0.0, 0.0, 0.22, 0.0), vec4(0.0, 0.42, 0.0, 0.0), vec4(0.0),
	vec4(0.0, 0.0, 0.0, 0.85), vec4(0.0, 0.3, 0.0, 0.0), vec4(0.3, 0.0, 0.0, 0.0), vec4(0.0), vec4(0.0), vec4(0.0), vec4(0.0), vec4(0.0) };
const vec2 WEAVE_TILE[12] = { vec2(7.0), vec2(9.0), vec2(8.0), vec2(8.0), vec2(9.0, 5.0), vec2(10.0), vec2(5.0), vec2(8.0), vec2(8.0), vec2(8.0), vec2(8.0), vec2(8.0) };

void fragment() {
	// Schattenschritt: Raster statt Transparenz
	if (fade < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))))) {
		discard;
	}
	int raw = clamp(int(UV2.x + 0.5), 0, 13);
	float is_face = float(raw >= 12);
	vec3 paint = mix(texture(face_m, UV).rgb, texture(face_f, UV).rgb, float(raw == 13)) * is_face;
	int slot = raw >= 12 ? 3 : raw;
	vec3 tinted[12] = { coat_color, shirt_color, pants_color, skin_color, hair_color, accent_color,
		vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0) };
	float speck = texture(grain, UV * TILE[slot] * 0.37).r;
	ALBEDO = (FIXED[slot] + tinted[slot]) * COLOR.rgb * mix(1.0, 0.82 + 0.36 * speck, min(BUMP[slot] * 1.4, 1.0));
	// Haut gedaempft und warm: sonst wirkt sie unter der Nachtbelichtung kreideweiss
	ALBEDO *= mix(vec3(1.0), skin_balance, float(slot == 3));
	float coolness = clamp((ALBEDO.b - ALBEDO.r) / max(ALBEDO.b, 0.001), 0.0, 1.0);
	float mute = mix(desaturate + cool_mute * coolness, skin_desaturate, float(slot == 3));
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722))), clamp(mute, 0.0, 1.0)) * night_tone;
	ALBEDO *= mix(vec3(1.0), vec3(1.0, 0.56, 0.54), paint.g) * (1.0 - 0.78 * paint.r);
	ALBEDO = mix(ALBEDO, hair_color * COLOR.rgb * 0.6, paint.b);
	ALBEDO *= 1.0 + dot(texture(cloth, UV * WEAVE_TILE[slot]) - 0.5, WEAVE_MIX[slot]);
	ROUGHNESS = ROUGH[slot];
	METALLIC = float(slot == 9 || slot == 10);
	SPECULAR = 0.25 + 0.1 * float(slot == 3);
	NORMAL_MAP = texture(weave, UV * TILE[slot]).rgb;
	NORMAL_MAP_DEPTH = BUMP[slot] * (1.0 - is_face);
	RIM = 0.12 * float(slot != 3);
	RIM_TINT = 0.7;
	EMISSION = float(slot == 8) * eye_glow.rgb * eye_glow.a * 1.4 + glow.rgb * glow.a * 0.8 + float(slot == 11) * vec3(1.0, 0.5, 0.18) * 3.5;
}
