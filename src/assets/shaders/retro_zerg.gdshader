shader_type spatial;
render_mode unshaded, cull_disabled;

// Pigments from ivory_larva.gdshader, in the same order as the swarm variants.
uniform int palette : hint_enum("Green", "Amber", "Violet") = 0;
uniform float edge_width : hint_range(0.0, 2.0, 0.05) = 0.75;
uniform float phase = 0.0;
uniform bool in_game = false;
instance uniform float swarm_variant = 0.0;
instance uniform float hit_overlay = 0.0;
instance uniform float tail_seed = -1.0;
varying flat vec3 facet;
varying vec3 edges;

void vertex() {
	edges = CUSTOM0.rgb;
	// Only filaments have a nonzero lane. Anchor their roots inside the shell.
	if (UV.y > 0.0) {
		int seed = tail_seed < 0.0 ? INSTANCE_ID : int(tail_seed);
		float lane = UV.y;
		// The batched light archetype shares one four-tail mesh. Recenter the
		// visible strands and collapse unused triangles to the tail root.
		bool hidden = false;
		if (in_game && tail_seed < 0.0) {
			int count = 1 + seed % 4;
			hidden = (lane - 1.5) >= float(count);
			float shift = 0.5 * float(4 - count);
			float spread = (0.17 - VERTEX.z) / 1.79;
			VERTEX.x += shift * (0.19 * 0.89 + spread * 0.38);
			lane += shift;
		}
		float t = clamp(-VERTEX.z / 1.6, 0.0, 1.0);
		float clock = in_game ? TIME * (6.4 + float(seed % 7) * 0.22) + float(seed % 31) * 0.83 : phase;
		float wave = clock - t * 9.5 + lane * 0.43;
		VERTEX.x += sin(wave) * smoothstep(0.0, 0.38, t) * (0.08 + 0.16 * t);
		VERTEX.y += cos(wave * 0.8) * 0.09 * t;
		if (hidden) {
			VERTEX = vec3(0.0);
		}
	}

	vec3 pigment = vec3(0.48, 1.0, 0.018);
	int variant_id = in_game ? int(swarm_variant) : palette;
	if (variant_id == 1) {
		pigment = vec3(1.0, 0.38, 0.008);
	} else if (variant_id == 2) {
		pigment = vec3(1.0, 0.035, 0.70);
	}
	vec3 ink = vec3(0.012, 0.006, 0.036);
	float tone = UV.x;
	if (tone < 0.5) {
		facet = ink;
	} else if (tone < 1.5) {
		facet = mix(ink, pigment, 0.14);
	} else if (tone < 2.5) {
		facet = mix(ink, pigment, 0.43);
	} else if (tone < 3.5) {
		facet = pigment;
	} else if (tone < 4.5) {
		facet = mix(pigment, vec3(1.0), 0.45);
	} else {
		facet = vec3(1.0, 0.96, 0.47);
	}
}

void fragment() {
	vec3 dx = dFdx(edges);
	vec3 dy = dFdy(edges);
	// Keep narrow plates and tails colored even at tactical zoom.
	vec3 width = min(sqrt(dx * dx + dy * dy) * edge_width, vec3(0.20));
	vec3 paint = any(lessThan(edges, width)) ? vec3(1.0) : facet;
	bool hit = hit_overlay > 0.5 || (COLOR.r > 0.9 && COLOR.g < 0.1);
	ALBEDO = hit ? vec3(1.0, 0.13, 0.04) : paint * COLOR.rgb;
}
