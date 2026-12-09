shader_type spatial;
render_mode unshaded;

// White is the default instance color in the pooled renderer.
// In the shared combat batch only regular allied shots have a high blue channel.
varying float along;
varying float is_bolt;

void vertex() {
	is_bolt = step(0.75, COLOR.b);
	along = VERTEX.x;
	if (is_bolt > 0.5) {
		// Local +X points forward. Keep the bright 21 x 7 body centered on the hit point.
		VERTEX *= vec3(18.0, 2.5, 3.5);
		VERTEX.x -= 7.5;
	} else {
		// Retain round silhouettes for hostile shots and debris in the same draw call.
		VERTEX = normalize(VERTEX) * 2.5;
	}
}

void fragment() {
	if (is_bolt > 0.5) {
		float x = along * 18.0 - 7.5;
		if ((x < -10.5 && x > -13.5) || (x < -18.5 && x > -21.5)) {
			discard;
		}
		float strength = x >= -10.5 ? 1.0 : (x >= -18.5 ? 0.35 : 0.12);
		ALBEDO = vec3(0.015, 0.86, 1.0) * strength;
		EMISSION = vec3(0.015, 0.65, 1.0) * strength * strength;
	} else {
		ALBEDO = COLOR.rgb;
	}
}
