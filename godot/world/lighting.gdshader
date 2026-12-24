shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D capture : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform sampler2D magma : filter_nearest, repeat_disable;
uniform bool ashlands;
uniform vec2 origin;
uniform vec2 view_size;
uniform vec2 cloud_origin;
uniform vec2 detail_origin;
uniform vec2 cover;
uniform vec4 lights[128]; // Center, radius, darkness removed.
uniform vec4 halos[96]; // Center, radius, intensity (negative for spires and altar).
uniform int light_count;
uniform int sight_count;
uniform int people_end;
uniform int halo_count;
uniform vec4 people_bounds;
uniform vec4 light_bounds;
uniform vec4 halo_bounds;
uniform float dusk;
uniform float darkness;

const float FULL_SIGHT = 0.18;

bool inside(vec2 point, vec4 bounds) {
	return all(greaterThanEqual(point, bounds.xy)) && all(lessThanEqual(point, bounds.zw));
}

float falloff(vec2 point, vec4 light) {
	return max(0.0, 1.0 - distance(point, light.xy) / light.z);
}

void fragment() {
	vec2 point = UV * view_size;
	vec3 rgb = texture(capture, SCREEN_UV).rgb;
	if (cover.y > 0.0) {
		vec2 uv = (point + cloud_origin) / vec2(2560.0, 1664.0);
		vec2 detail = (point + detail_origin) / vec2(1430.0, 973.0);
		float density = mix(texture(clouds, uv).r, texture(clouds, detail).r, 0.25);
		float shadow = smoothstep(cover.x - 0.09, cover.x + 0.09, density);
		rgb *= 1.0 - vec3(0.36, 0.29, 0.2) * shadow * cover.y * (1.0 - 0.5 * darkness);
		if (ashlands) {
			// A lower bank of smoke shears across the slower cloud shadows.
			vec2 drift = (point + cloud_origin) / vec2(690.0, 372.0);
			float curl = texture(clouds, (point + detail_origin) / vec2(224.0, 146.0)).r;
			float smoke = texture(clouds, drift + vec2(curl, density) * 0.072).r;
			float haze = smoothstep(0.42, 0.77, mix(smoke, curl, 0.23));
			vec3 ash = mix(vec3(0.15, 0.17, 0.22), vec3(0.60, 0.66, 0.69), density);
			rgb = mix(rgb, ash, haze * min(cover.y * 0.54, 0.38));
		}
	}
	rgb = mix(rgb, vec3(200.0, 76.0, 25.0) / 255.0, dusk * 0.17);
	float shade = darkness * 0.54;
	float sight = 0.0;
	if (light_count > 0) {
		sight = falloff(point, lights[0]);
		shade *= 1.0 - sight * lights[0].w;
		if (inside(point, light_bounds)) {
			for (int i = people_end; i < light_count; i++) {
				float light = falloff(point, lights[i]);
				if (i < sight_count) {
					sight = max(sight, light);
				}
				shade *= 1.0 - light * lights[i].w;
			}
		}
		// People grant sight only. Once the fog is clear, more sight cannot change the pixel.
		if (inside(point, people_bounds)) {
			for (int i = 1; i < people_end && sight < FULL_SIGHT; i++) {
				sight = max(sight, falloff(point, lights[i]));
			}
		}
	}
	shade += darkness * 0.32 * (1.0 - smoothstep(0.0, FULL_SIGHT, sight));
	if (ashlands) {
		vec2 uv = (point + origin) / vec2(textureSize(magma, 0));
		float heat = texture(magma, uv).r;
		float molten = smoothstep(0.1, 0.65, rgb.r);
		shade *= 1.0 - heat * (0.7 + 0.28 * molten);
		rgb += vec3(0.19, 0.09, 0.02) * darkness * heat * (0.36 + molten);
	}
	rgb = mix(rgb, vec3(8.0, 23.0, 39.0) / 255.0, shade);
	if (inside(point, halo_bounds)) {
		for (int i = 0; i < halo_count; i++) {
			vec4 halo = halos[i];
			vec3 hue = halo.w < 0.0 ? vec3(182.0, 112.0, 193.0) : vec3(255.0, 106.0, 23.0);
			// The Canvas gradient interpolates both RGB and alpha to transparent black.
			float attenuation = falloff(point, halo);
			float power = attenuation * attenuation * abs(halo.w);
			rgb += (vec3(1.0) - rgb) * hue / 255.0 * power;
		}
	}
	COLOR = vec4(rgb, 1.0);
}
