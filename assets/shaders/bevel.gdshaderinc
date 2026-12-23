// Kantenfase ohne zusaetzliche Geometrie (Stilblatt: harte Gegenstaende mit Fase).
// Einheitswuerfel/-zylinder der Instanzen: nahe einer Kante kippt die Normale zur Nachbarflaeche.
// Vertex: bevel_vertex.gdshaderinc innerhalb von vertex() einbinden. Fragment: NORMAL = bevel_normal(NORMAL, VIEW_MATRIX).

const float BEVEL_M = 0.014;

varying vec3 b_local;
varying flat vec3 b_face;
varying flat vec3 b_scale;
varying flat vec3 b_axis_x;
varying flat vec3 b_axis_y;
varying flat vec3 b_axis_z;

vec3 bevel_normal(vec3 normal, mat4 view) {
	// nur achsparallele Flaechen (Quader, Deckel); runde Flaechen bleiben
	vec3 face = abs(b_face);
	float flat_face = step(0.999, max(face.x, max(face.y, face.z)));
	vec3 dist = max((vec3(0.5) - abs(b_local)) * b_scale, vec3(0.0));
	vec3 width = min(vec3(BEVEL_M), b_scale * 0.25);
	// in der Ferne (Fase schmaler als ein Bildpunkt) ausblenden
	float fade = 1.0 - smoothstep(0.5, 1.5, length(fwidth(b_local * b_scale)) / BEVEL_M);
	vec3 bend = (vec3(1.0) - smoothstep(vec3(0.0), width, dist)) * (vec3(1.0) - step(vec3(0.999), face)) * flat_face * fade;
	vec3 world = b_axis_x * sign(b_local.x) * bend.x + b_axis_y * sign(b_local.y) * bend.y
		+ b_axis_z * sign(b_local.z) * bend.z;
	return normalize(normal + (view * vec4(world, 0.0)).xyz * 0.9);
}
