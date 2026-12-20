shader_type canvas_item;
render_mode unshaded;

uniform float seconds;

float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 t = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	float a = mix(grain(i), grain(i + vec2(1, 0)), t.x);
	float b = mix(grain(i + vec2(0, 1)), grain(i + vec2(1, 1)), t.x);
	return mix(a, b, t.y);
}

vec3 lava_surface(vec2 flow, float depth, float swell, float speck) {
	float eddy = field(flow / vec2(18.0, 10.0));
	flow.y += 14.0 * swell + 2.8 * eddy + flow.x * 0.075;

	// Narrow cracks move with the crust. Brighter streaks run faster underneath.
	float crust = field(flow / vec2(42.0, 10.0));
	float chips = field(flow / vec2(10.0, 4.0));
	float streak = field((flow - vec2(seconds * 2.0, 0.0)) / vec2(8.0, 1.65));
	float seam = abs(crust + (chips - 0.5) * 0.29 + (streak - 0.5) * 0.085 - 0.5);

	float melt = 1.0 - smoothstep(0.0, 0.32, seam);
	float core = 1.0 - smoothstep(0.0, 0.058, seam);
	float heat = melt * 0.38 + core * 0.16 + (swell - 0.5) * 0.32 + eddy * 0.23 + chips * 0.34;
	heat += (streak - 0.5) * 0.24 + (1.0 - depth) * 0.4;
	heat += smoothstep(0.978, 1.0, speck) * 0.21;
	heat = floor(heat * 22.0 + speck * 1.8) / 22.0;

	vec3 rock = mix(vec3(0.08, 0.066, 0.09), vec3(0.16, 0.13, 0.14), floor(streak * 4.0) / 3.0);
	vec3 lava = mix(rock, vec3(0.49, 0.175, 0.12), smoothstep(0.4, 0.76, heat));
	lava = mix(lava, vec3(0.96, 0.45, 0.18), smoothstep(0.71, 0.91, heat));
	lava = mix(lava, vec3(1.0, 0.82, 0.48), smoothstep(0.9, 1.03, heat));
	return mix(lava, vec3(1.0, 0.97, 0.83), smoothstep(1.0, 1.12, heat));
}

void fragment() {
	// Only the glow uses the 32-pixel average. A filtered shore would cover narrow crossings.
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	float depth = texelFetch(TEXTURE, ivec2(p), 0).r;
	float spill = max(0.0, textureLod(TEXTURE, UV, 5.0).r - 0.04);
	if (depth == 0.0 && spill == 0.0) {
		discard;
	}

	vec2 flow = p + seconds * vec2(-1.85, 0.28);
	float swell = field(flow / vec2(54.0, 27.0) + vec2(0.0, seconds * 0.036));
	float speck = grain(p);
	if (depth < 0.7) {
		float glow = spill * 0.46 + depth * depth * (0.28 + speck * 0.54);
		COLOR = vec4(1.0, 0.36 + swell * 0.16, 0.15, glow * (0.36 + 1.33 * swell));
	} else {
		COLOR = vec4(lava_surface(flow, depth, swell, speck), 1.0);
	}
}
