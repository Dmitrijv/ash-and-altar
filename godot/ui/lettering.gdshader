shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grain : source_color, filter_nearest, repeat_enable;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	// Only the white lettering receives the metal finish. Preserve its bevel and shadow.
	if (COLOR.b > 0.99) {
		float y = point.y;
		float t = y < 162.0 ? (y - 72.4) / 84.6 : (y < 209.0 ? (y - 171.4) / 35.6 : (y - 215.0) / 73.0);
		vec3 metal = mix(vec3(184., 167., 140.), vec3(242., 231., 212.), clamp(t / 0.36, 0., 1.));
		metal = mix(metal, vec3(206., 188., 162.), clamp((t - 0.36) / 0.32, 0., 1.));
		metal = mix(metal, vec3(150., 101., 70.), clamp((t - 0.68) / 0.32, 0., 1.));
		vec4 fleck = texture(grain, point / 96.0);
		COLOR.rgb = mix(metal / 255.0, fleck.rgb, fleck.a * 0.46);
	}
}
