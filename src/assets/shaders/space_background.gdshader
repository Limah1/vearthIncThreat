shader_type canvas_item;
render_mode unshaded;

// Screen-space stars stay sharp at every tactical zoom.
vec2 star_hash(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.xx + seed.yz) * seed.zy);
}

float cloud(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(star_hash(i).x, star_hash(i + vec2(1, 0)).x, f.x),
		mix(star_hash(i + vec2(0, 1)).x, star_hash(i + vec2(1, 1)).x, f.x), f.y);
}

vec3 stars(vec2 pixel, float spacing, float radius) {
	vec2 cell = floor(pixel / spacing);
	vec2 seed = star_hash(cell);
	vec2 d = abs(fract(pixel / spacing) - (0.10 + 0.8 * seed)) * spacing;
	float strength = fract(seed.y * 47.17);
	float r = radius * (0.57 + 0.68 * strength);
	float light = 1.0 - smoothstep(0.0, r + 0.45, length(d));
	if (strength > 0.93 && radius > 1.0) {
		float rays = max(0.0, 1.0 - min(d.x, d.y) * 1.25 - max(d.x, d.y) / 5.0);
		light += rays * 0.48 + 0.17 * (1.0 - smoothstep(0.0, 7.0, length(d)));
	}
	return mix(vec3(0.38, 0.78, 1.0), vec3(0.99, 0.93, 0.8), seed.x)
		* light * (0.20 + 0.66 * strength) * (0.90 + 0.10 * sin(TIME * 1.25 + seed.y * 53.0));
}

void fragment() {
	vec2 grid = vec2(540.0 * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 540.0);
	vec2 p = floor(UV * grid) / grid - 0.5;
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 q = vec2(p.x + p.y * 0.45, p.y - p.x * 0.45);
	float mist = cloud(q * vec2(3.5, 6.0) + vec2(8.7, 2.6));
	float dust = cloud(q * vec2(9.0, 18.0) + mist);
	float band = abs(q.y + 0.16 * sin(q.x * 5.0) + 0.21 * mist - 0.10);
	float veil = (1.0 - smoothstep(0.0, 0.44, band)) * (0.20 + 0.53 * mist + 0.27 * dust);
	float edge = smoothstep(0.19, 0.84, length(p));
	float grit = cloud(q*vec2(60.0,145.0) + dust);
	float filaments = cloud(q * vec2(15.0,83.0) + 2.4*dust + mist);
	float density = smoothstep(0.24,0.86,veil + 0.11*grit + 0.13*filaments);
	density = floor(density * 31.0) / 31.0;
	vec3 space = vec3(0.022,0.016,0.047);
	space += mix(vec3(0.19,0.018,0.052),vec3(0.65,0.075,0.085),dust*grit)
		* density * (0.21 + edge);
	vec2 pixel = FRAGCOORD.xy;
	space += (stars(pixel, 34.0, 0.88) * 0.7 + stars(pixel + 94.0, 105.0, 1.42))
		* (0.56 + 0.4 * edge);
	space += vec3(0.36,0.036,0.025)*density*density*filaments*edge;
	COLOR = vec4(space, 1.0);
}
