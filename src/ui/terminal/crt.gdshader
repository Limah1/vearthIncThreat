shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D phosphor : filter_linear, repeat_disable;
uniform float strength : hint_range(0.0,1.0) = 0.68;
uniform float bend = 0.023;
uniform float power_off : hint_range(0.0,1.0) = 0.0;

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	// Fit the curved raster to the physical corners. Keep in sync with monitor_uv.
	vec2 uv = 0.5 + q * (1.0 + bend * dot(q,q)) * 0.5 / (1.0 + 2.0 * bend);
	vec2 scale = vec2(1.0 - smoothstep(0.62, 1.0, power_off),
		mix(1.0, 0.008, smoothstep(0.0, 0.68, power_off)));
	uv = 0.5 + (uv - 0.5) / max(scale, vec2(0.001));
	float scan = 0.5 + 0.5 * cos(uv.y * 1507.964);
	float light = texture(phosphor,uv).r;
	float bleed = texture(phosphor,uv+vec2(0.0017,0.)).r + texture(phosphor,uv-vec2(0.0017,0.)).r;
	light = mix(light,bleed*0.5,0.09*strength);
	light *= 1.0 - strength * (0.19*scan + 0.13*dot(q,q));
	light += 0.008 + strength * 0.04*smoothstep(0.75,1.4,-q.y-q.x*0.42);
	vec2 edge = abs(q) / max(scale, vec2(0.001));
	ALBEDO = vec3(light*(1.0-smoothstep(0.996,1.0,max(edge.x,edge.y)))*(1.0-power_off));
}
