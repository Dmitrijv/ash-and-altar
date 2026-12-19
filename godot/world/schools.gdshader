shader_type canvas_item;
render_mode unshaded;

uniform sampler2D water_mask : filter_nearest, repeat_disable;
uniform vec2 origin;
uniform vec2 view_size;

void fragment() {
	vec2 point = origin + SCREEN_UV * view_size;
	COLOR.a *= texture(water_mask, point / vec2(textureSize(water_mask, 0))).r;
}
