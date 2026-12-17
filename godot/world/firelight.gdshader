shader_type canvas_item;
render_mode unshaded, blend_add;

// Use the same pre-lighting capture as lighting.gdshader so occluders receive the glow too.
uniform sampler2D capture : hint_screen_texture, filter_nearest, repeat_disable;
uniform float strength;

void fragment() {
	vec3 surface = texture(capture, SCREEN_UV).rgb;
	float glow = max(0.0, 1.0 - length(UV * 2.0 - 1.0));
	vec3 warmth = vec3(1.0, 0.53, 0.15) * (0.18 + surface);
	warmth += vec3(0.0, 0.12, 0.32) * smoothstep(0.55, 0.95, surface.g);
	COLOR = vec4(warmth * glow * glow * strength, 1.0);
}
