shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

instance uniform float charge : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shadow_blue : source_color = vec3(0.105, 0.205, 0.78);
uniform vec3 arc_blue : source_color = vec3(0.23, 0.54, 1.0);
uniform vec3 plasma : source_color = vec3(0.20, 0.94, 1.0);
uniform vec3 crest : source_color = vec3(0.82, 1.0, 1.0);
uniform float pixel_size : hint_range(1.0, 5.0) = 2.5;
uniform float flow_speed : hint_range(0.0, 2.0) = 0.65;

varying vec2 field_pos;

float hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise2d(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x),
		f.y
	);
}

void vertex() {
	// Raise the membrane slightly between the two ends of the generator.
	field_pos = VERTEX.xz;
	vec2 q = VERTEX.xz / vec2(45.0, 145.0);
	VERTEX.y += 3.5 * (1.0 - q.x * q.x) * (1.0 - q.y * q.y);
}

void fragment() {
	// Work in local units so the pixels turn with the 90 x 290 block.
	vec2 point = (floor(field_pos / pixel_size) + 0.5) * pixel_size;
	vec2 p = (point + vec2(40.0, 0.0)) / vec2(85.0, 145.0);
	// A broader crown than a semicircle keeps the tips near the snap points.
	float radius = pow(pow(abs(p.x), 2.5) + pow(abs(p.y), 2.5), 0.4);
	float edge = 1.0 - radius;
	float mask = step(0.0, edge) * smoothstep(-0.02, 0.08, p.x);

	// Stretch and bend noise along rays flowing out of the central lens.
	float t = TIME * flow_speed;
	float angle = atan(p.y, max(0.01, p.x));
	vec2 ray = vec2(angle * 5.0, radius * 2.8 - t);
	float drift = noise2d(ray * vec2(0.7, 1.3));
	float ripple = noise2d(ray * 3.1 + vec2(drift, t));
	ray.x += radius * (0.86 * drift + 0.38 * ripple - 0.62);
	float stream = noise2d(ray + vec2(17.0, 0.0));
	float strand = noise2d(ray * vec2(3.7, 1.6) + vec2(stream, -t));
	float veins = 1.0 - smoothstep(0.02, 0.15, abs(strand + 0.4 * stream - 0.7));
	float intensity = smoothstep(0.28, 0.92, stream) * 0.52 + veins * (0.23 + drift * 0.38);
	intensity *= 1.0 - smoothstep(0.46, 1.0, radius) * 0.62;
	intensity += 0.66 * (1.0 - smoothstep(0.04, 0.46, radius));

	// Stepped highlights keep the silhouette readable without bloom.
	float halo = 1.0 - smoothstep(0.0, 0.16, edge);
	float rim = 1.0 - step(0.032, edge);
	// Return the arc to the ends of the rails, even when blocks meet end to end.
	float tip = smoothstep(0.64, 0.86, abs(p.y));
	float rail = 1.0 - smoothstep(0.016, 0.074, abs(p.x - 0.085));
	intensity += halo * (0.4 + 0.3 * drift) + rim * 0.45;
	intensity += tip * rail * (0.45 + 0.32 * ripple);
	intensity = floor(clamp(intensity, 0.0, 1.0) * 8.0) / 8.0;
	vec3 color = mix(shadow_blue, arc_blue, smoothstep(0.0, 0.48, intensity));
	color = mix(color, plasma, smoothstep(0.40, 0.78, intensity));
	color = mix(color, crest, smoothstep(0.76, 1.0, intensity));
	ALBEDO = color * (1.0 + intensity * 0.65);
	ALPHA = mask * charge * (0.16 + 0.78 * intensity);
}
