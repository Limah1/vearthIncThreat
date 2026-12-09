shader_type spatial;

uniform vec4 shell_color : source_color = vec4(0.96, 0.85, 0.68, 1.0);
uniform vec4 marking_color : source_color = vec4(0.84, 0.23, 0.12, 1.0);
uniform vec4 flesh_color : source_color = vec4(0.65, 0.16, 0.20, 1.0);

void vertex() {
	// The mesh stores a separate UV range along the three flagella.
	float weight = clamp((UV.x - 0.3) / 0.65, 0.0, 1.0);
	float phase = TIME * 4.0 - weight * 5.0 + float(INSTANCE_ID % 31) * 0.83;
	VERTEX.x += sin(phase + VERTEX.x * 0.08) * weight * 4.0;
}

void fragment() {
	vec3 pigment = shell_color.rgb;
	if (UV.x >= 0.29) {
		pigment = mix(flesh_color.rgb, shell_color.rgb, smoothstep(0.63, 0.96, UV.x));
	} else if (UV.x > 0.1) {
		pigment = marking_color.rgb;
	}
	ALBEDO = pigment * COLOR.rgb;
	EMISSION = ALBEDO * ((UV.x > 0.1 && UV.x < 0.29) ? 1.2 : 0.32);
	ROUGHNESS = 0.88;
}
