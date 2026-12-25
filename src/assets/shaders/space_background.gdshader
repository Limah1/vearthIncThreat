shader_type canvas_item;
render_mode unshaded;

uniform bool space_events_enabled = false;

// Screen-space stars stay sharp at every tactical zoom.
vec2 star_hash(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.xx + seed.yz) * seed.zy);
}

float star_flash(vec2 cell, float phase) {
	float clock = TIME + phase * 8.0;
	float cycle = floor(clock / 8.0);
	vec2 event_seed = star_hash(cell + vec2(cycle * 17.0, 43.0));
	float elapsed = mod(clock, 8.0) - event_seed.y * 7.4;
	if (event_seed.x < 0.87 || elapsed < 0.0 || elapsed >= 0.6) {
		return 0.0;
	}
	// Six animation frames: a pinprick opens into a four-point star.
	float frame = floor(elapsed * 10.0);
	return min(frame + 1.0, 6.0 - frame);
}

vec3 stars(vec2 pixel, float spacing, bool foreground) {
	vec2 cell = floor(pixel / spacing);
	vec2 seed = star_hash(cell + vec2(spacing, 13.0));
	vec2 center = floor(seed * (spacing - 6.0)) + 3.0;
	vec2 d = abs(pixel - cell * spacing - center);
	float radius = max(d.x, d.y);
	if (radius > 3.0) {
		return vec3(0.0);
	}

	float strength = fract(seed.y * 47.17);
	vec3 tint = mix(vec3(0.52, 0.72, 1.0), vec3(1.0, 0.94, 0.80), seed.x);
	if (!foreground) {
		return radius == 0.0 ? tint * (0.12 + 0.24 * strength) : vec3(0.0);
	}

	float flash = space_events_enabled ? star_flash(cell, seed.x) : 0.0;
	if (radius == 0.0) {
		return tint * min(1.0, 0.42 + 0.32 * strength + 0.2 * flash);
	}
	float arm = max(step(0.91, strength), flash);
	if (min(d.x, d.y) == 0.0 && radius <= arm) {
		return tint * (0.25 + 0.16 * (arm - radius));
	}
	return vec3(0.0);
}

vec3 shooting_star(vec2 pixel, vec2 grid) {
	float cycle = floor(TIME / 15.0);
	vec2 event_seed = star_hash(vec2(cycle + 71.0, 29.0));
	float travel = (mod(TIME, 15.0) - mix(2.0, 11.0, event_seed.x)) / 1.3;
	if (travel < 0.0 || travel > 1.0) {
		return vec3(0.0);
	}

	float direction = mix(-1.0, 1.0, step(0.5, event_seed.y));
	vec2 start = vec2(mix(grid.x + 36.0, -36.0, step(0.0, direction)),
		grid.y * mix(0.08, 0.42, fract(event_seed.y * 17.0)));
	vec2 path = vec2(direction * (grid.x + 72.0), grid.y * mix(0.23, 0.43, event_seed.x));
	vec2 offset = floor(start + path * travel) - pixel;
	if (abs(offset.x) + abs(offset.y) <= 1.0) {
		return vec3(0.85, 0.92, 1.0);
	}

	// Snap each column of the trail to a single row, leaving gaps at the tip.
	float behind = offset.x * direction;
	float row = floor(behind * path.y / abs(path.x) + 0.5);
	if (behind < 1.0 || behind > 32.0 || offset.y != row) {
		return vec3(0.0);
	}
	if (behind > 20.0 && mod(behind, 4.0) >= 2.0) {
		return vec3(0.0);
	}
	float shade = 1.0 - floor((behind - 1.0) / 8.0) * 0.25;
	return vec3(0.42, 0.62, 0.86) * shade;
}

void fragment() {
	vec2 screen = 1.0 / SCREEN_PIXEL_SIZE;
	float pixel_size = max(1.0, round(screen.y / 540.0));
	vec2 grid = ceil(screen / pixel_size);
	vec2 pixel = floor(FRAGCOORD.xy / pixel_size);
	vec3 space = max(stars(pixel, 26.0, false), stars(pixel, 58.0, true));
	if (space_events_enabled) {
		space = max(space, shooting_star(pixel, grid));
	}
	COLOR = vec4(space, 1.0);
}
