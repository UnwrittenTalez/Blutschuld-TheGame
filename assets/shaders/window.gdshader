// Erleuchtetes Fenster: warmes Kerzenlicht mit leichtem Flackern, Farbe und Staerke je Instanz.
shader_type spatial;
render_mode unshaded;

uniform float strength = 1.6;

varying vec3 w_pos;

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float phase = dot(floor(w_pos * 0.7), vec3(12.9, 4.1, 7.7));
	float flicker = 0.93 + 0.07 * sin(TIME * 7.0 + phase) * sin(TIME * 3.1 + phase * 1.7);
	float cloth = 0.8 + 0.2 * sin(w_pos.y * 9.0 + phase);
	ALBEDO = COLOR.rgb * strength * flicker * cloth;
}
