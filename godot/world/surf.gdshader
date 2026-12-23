shader_type canvas_item;
render_mode unshaded;

uniform float seconds;
uniform float gale;

void fragment() {
	float depth = (COLOR.r - 0.5) * 24.0;
	if (depth <= 0.0) {
		discard;
	}
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	float swell = seconds * 1.65 + p.x * 0.037 + p.y * 0.061;
	float chop = sin(p.x * 0.23 + p.y * 0.17 + seconds * 2.8);
	float wash = 4.0 + 2.8 * sin(swell) + chop + gale * 1.8;
	float foam = 1.0 - smoothstep(0.7, 2.1, abs(depth - wash));
	float lace = sin(p.y * 2.11 + sin(p.x * 0.31) + swell);
	float alpha = foam * (0.63 + 0.23 * lace);
	if (depth < wash) {
		alpha = max(alpha, 0.17 + 0.11 * lace);
	}
	// Broken whitecaps travel inland from the north.
	float drift = sin(p.x * 0.022 - p.y * 0.045 + seconds * 0.6);
	float crest = sin(p.y * 0.32 - seconds * 2.7 + 0.7 * sin(p.x * 0.056 + swell) + drift);
	float light = crest + 0.41 * sin(swell + p.x * 0.074 + 2.8 * drift) + 0.14 * chop;
	if (light > 1.43 - 0.1 * gale) {
		alpha = max(alpha, 0.39 + 0.16 * gale);
	} else if (light > 1.08) {
		alpha = max(alpha, 0.10);
	}
	COLOR = vec4(0.85, 0.98, 0.91, alpha);
}
