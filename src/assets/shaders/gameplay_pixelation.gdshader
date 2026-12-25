shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	// Sample the same texel across each 2x2 block before the HUD is drawn.
	vec2 pixel = floor(FRAGCOORD.xy / 2.0) * 2.0 + 0.5;
	COLOR = textureLod(screen_texture, pixel * SCREEN_PIXEL_SIZE, 0.0);
}
