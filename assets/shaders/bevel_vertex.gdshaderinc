// Teil von vertex(): Werte fuer die Kantenfase (bevel.gdshaderinc).
	b_local = VERTEX;
	b_face = NORMAL;
	b_scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	b_axis_x = MODEL_MATRIX[0].xyz / max(b_scale.x, 1e-5);
	b_axis_y = MODEL_MATRIX[1].xyz / max(b_scale.y, 1e-5);
	b_axis_z = MODEL_MATRIX[2].xyz / max(b_scale.z, 1e-5);
