shader_type spatial;
render_mode unshaded, cull_disabled;

uniform bool draw_edges = true;
uniform float edge_width : hint_range(0.0, 2.0, 0.05) = 0.65;
instance uniform float armor_wear = 0.0;
varying vec2 plate_position;
varying vec3 edges;
varying flat vec3 ink;
varying flat float weight;

void vertex() {
	plate_position = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	edges = vec3(UV, UV2.x);
	weight = UV2.y;
	ink = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec3 dx = dFdx(edges);
	vec3 dy = dFdy(edges);
	vec3 gradient = sqrt(dx * dx + dy * dy);
	// Limit the stroke to a quarter of the face on very thin panels.
	vec3 width = min(gradient * edge_width * weight, vec3(0.25));
	bool border = any(lessThan(edges, width));
	vec3 paint = ink;
	vec3 trim = vec3(1.0);
	if (armor_wear > 0.5) {
		// Damage is anchored to the hull. The pattern stays put during rotation.
		vec2 cell = floor(plate_position * 0.24);
		float wear = fract(sin(dot(cell, vec2(41.17, 17.13))) * 5287.4);
		float gray = dot(ink, vec3(0.21, 0.72, 0.07));
		if (armor_wear > 2.5) {
			paint = vec3(0.034 + 0.16 * gray);
			trim = vec3(0.18);
		} else {
			float critical = step(1.5, armor_wear);
			paint = mix(ink, vec3(gray), 0.28 + critical * 0.38);
			paint *= 0.70 - critical * 0.33;
			if (wear > 0.87 - critical * 0.15) {
				paint = mix(vec3(0.024, 0.019, 0.042), vec3(0.74, 0.075, 0.008), critical * step(0.94, wear));
			}
			trim = mix(vec3(0.75, 0.66, 0.55), vec3(1.0, 0.20, 0.035), critical);
		}
	}
	ALBEDO = (draw_edges && border) ? trim : paint;
}
