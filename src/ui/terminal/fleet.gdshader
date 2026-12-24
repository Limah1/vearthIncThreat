shader_type canvas_item;

// Monochrome camera feed, limited to the fleet illustration and wordmark.
void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float beam = 0.92 + 0.08 * cos(FRAGCOORD.y * 2.094395);
	float level = floor(smoothstep(0.015, 0.88, luma) * 15.0 + 0.5) / 15.0;
	COLOR.rgb = vec3(1.0, 0.995, 0.965) * level * beam;
}
