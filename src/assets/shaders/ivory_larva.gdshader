shader_type spatial;

uniform vec4 shell_color : source_color = vec4(0.96, 0.85, 0.68, 1.0);
uniform vec4 marking_color : source_color = vec4(0.84, 0.23, 0.12, 1.0);
uniform vec4 flesh_color : source_color = vec4(0.65, 0.16, 0.20, 1.0);

// Pooled enemies share this material. Zero keeps the original green palette.
instance uniform float swarm_variant = 0.0;
instance uniform float hit_overlay = 0.0;

void vertex() {
	// The mesh stores a separate UV range along the three flagella.
	float weight = clamp((UV.x - 0.3) / 0.65, 0.0, 1.0);
	float phase = TIME * 4.0 - weight * 5.0 + float(INSTANCE_ID % 31) * 0.83;
	VERTEX.x += sin(phase + VERTEX.x * 0.08) * weight * 4.0;
}

void fragment() {
	vec3 shell = shell_color.rgb;
	vec3 stripe = marking_color.rgb;
	vec3 flesh = flesh_color.rgb;
	if (swarm_variant > 0.5) {
		bool heavy = swarm_variant > 1.5;
		shell = heavy ? vec3(0.70, 0.08, 0.97) : vec3(1.0, 0.34, 0.015);
		stripe = heavy ? vec3(1.0, 0.48, 0.91) : vec3(1.0, 0.87, 0.14);
		flesh = shell * 0.42;
	}
	vec3 pigment = shell;
	if (UV.x >= 0.29) {
		pigment = mix(flesh, shell, smoothstep(0.63, 0.96, UV.x));
	} else if (UV.x > 0.1) {
		pigment = stripe;
	}
	// Instanced swarms encode a hit in the batch color. Pooled actors set
	// hit_overlay independently, so the tint follows the animated flagella.
	bool hit = hit_overlay > 0.5 || (COLOR.r > 0.9 && COLOR.g < 0.1);
	vec3 normal_color = pigment * COLOR.rgb;
	vec3 hit_color = mix(pigment, vec3(1.0, 0.003, 0.009), 0.94);
	ALBEDO = hit ? hit_color : normal_color;
	float energy = (UV.x > 0.1 && UV.x < 0.29) ? 1.2 : 0.32;
	EMISSION = hit ? vec3(0.85, 0.0, 0.002) : ALBEDO * energy;
	ROUGHNESS = 0.88;
}
