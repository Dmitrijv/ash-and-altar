shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D capture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform vec2 cloud_origin;
uniform float cover;
uniform vec4 lights[128]; // Center, radius, darkness removed.
uniform vec4 halos[96]; // Center, radius, intensity (negative for spires and altar).
uniform int light_count;
uniform int sight_count;
uniform int halo_count;
uniform float dusk;
uniform float darkness;

float falloff(vec2 point, vec4 light) {
	return max(0.0, 1.0 - distance(point, light.xy) / light.z);
}

void fragment() {
	vec2 point = UV * vec2(640.0, 360.0);
	vec3 rgb = texture(capture, SCREEN_UV).rgb;
	if (cover > 0.0) {
		vec2 uv = (point + cloud_origin) / vec2(2560.0, 1664.0);
		float shadow = smoothstep(0.39, 0.61, texture(clouds, uv).r);
		rgb *= 1.0 - vec3(0.36, 0.29, 0.2) * shadow * cover * (1.0 - 0.5 * darkness);
	}
	rgb = mix(rgb, vec3(200.0, 76.0, 25.0) / 255.0, dusk * 0.17);
	float shade = darkness * 0.54;
	float sight = 0.0;
	for (int i = 0; i < light_count; i++) {
		float light = falloff(point, lights[i]);
		if (i < sight_count) {
			sight = max(sight, light);
		}
		shade *= 1.0 - light * lights[i].w;
	}
	shade += darkness * 0.32 * (1.0 - smoothstep(0.0, 0.18, sight));
	rgb = mix(rgb, vec3(8.0, 23.0, 39.0) / 255.0, shade);
	for (int i = 0; i < halo_count; i++) {
		vec4 halo = halos[i];
		vec3 hue = halo.w < 0.0 ? vec3(182.0, 112.0, 193.0) : vec3(255.0, 106.0, 23.0);
		// The Canvas gradient interpolates both RGB and alpha to transparent black.
		float attenuation = falloff(point, halo);
		float power = attenuation * attenuation * abs(halo.w);
		rgb += (vec3(1.0) - rgb) * hue / 255.0 * power;
	}
	COLOR = vec4(rgb, 1.0);
}
