shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

instance uniform float swarm_variant = 0.0;
instance uniform float hit_overlay = 0.0;
instance uniform float tail_seed = -1.0;
varying vec2 local_pos;
varying float phase;
varying flat int tail_count;

void vertex() {
	local_pos = VERTEX.xz;
	int seed = tail_seed < 0.0 ? INSTANCE_ID : int(tail_seed);
	tail_count = 1 + seed % 4;
	phase = TIME * (6.4 + float(seed % 7) * 0.22) + float(seed % 31) * 0.83;
}

void fragment() {
	// A continuous delta shell, with swept tips and a recessed trailing edge.
	vec2 p = local_pos;
	vec2 texel = floor(p * 0.625 + 0.5) * 1.6;
	float side = abs(p.x);
	float sweep = smoothstep(7.0, 16.0, side);
	float bow = min(18.0 - 1.32*side, 22.5 - 1.99*side);
	float stern = -11.8 - 6.2*sweep;
	float edge = min(min(bow - p.y, p.y - stern), 17.5 - side);
	float body = smoothstep(-1.0, 0.9, edge);
	float strand = 0.0;
	float t = clamp((-p.y - 10.0) / 53.0, 0.0, 1.0);
	if (p.y < -10.0) {
		float spread = smoothstep(0.0, 0.78, t);
		float half_width = mix(2.65, 1.15, t);
		for (int i = 0; i < 4; i++) {
			if (i >= tail_count) { break; }
			float lane = float(i) - 0.5 * float(tail_count - 1);
			float bend = sin(phase - t * 9.5 + lane * 0.43);
			float x = lane * (7.0 + 7.0 * spread) + bend * (3.0 + 7.0*t) * smoothstep(0.0,0.28,t);
			float dist = abs(p.x - x);
			strand = max(strand, 1.0 - smoothstep(half_width - 0.85, half_width + 1.0, dist));
		}
	}
	float opacity = max(body, strand * (0.94 - 0.24*t));
	if (opacity < 0.02) { discard; }
	vec3 pigment = vec3(0.48,1.0,0.018);
	if (swarm_variant > 0.5) {
		pigment = swarm_variant > 1.5 ? vec3(1.0,0.035,0.70) : vec3(1.0,0.38,0.008);
	}
	// Quantized, asymmetric lighting keeps the silhouette readable at tactical zoom.
	float wing = abs(texel.x);
	float bevel = min(18.0 - 1.32*wing, 22.5 - 1.99*wing) - texel.y;
	float shade = texel.x < 0.0 ? 0.92 : 0.68;
	if (wing > 5.0 - 0.18*texel.y) {
		shade = texel.x < 0.0 ? 0.55 : 0.32;
	}
	if (wing > 10.0 && texel.y < -7.0) { shade *= 0.65; }
	vec3 shell = mix(vec3(0.058,0.03,0.095),pigment,shade);
	// Small irregular scales only along the flanks. Leave the middle clear.
	float scales = fract(sin(dot(texel,vec2(14.27,71.91))) * 4375.0);
	if (wing > 6.0 && scales > 0.71) { shell *= 0.72; }
	if (bevel < 4.0) {
		shell = mix(pigment,vec3(1.0,0.97,0.88),texel.x < 0.0 ? 0.46 : 0.15);
	}
	float pulse = 0.84 + 0.16*sin(phase - t*12.0);
	vec3 filament = mix(pigment,vec3(0.40,0.24,0.54),0.24 + 0.26*t)*pulse;
	vec3 ship = mix(filament,shell,body);
	bool hit = hit_overlay > 0.5 || (COLOR.r > 0.9 && COLOR.g < 0.1);
	ALBEDO = hit ? vec3(1.0,0.13,0.04) : ship * COLOR.rgb;
	ALPHA = opacity;
}
