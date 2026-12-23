shader_type canvas_item;
render_mode unshaded;

uniform int columns;
uniform vec2 origin;
uniform float seconds;
uniform float strength;
uniform bool snow;
uniform bool cinders;
uniform float storm;
uniform float gale;
uniform float breeze;
uniform bool ground;

varying float impact;
varying vec2 pixel;

// Each world cell has its own cadence. Scatter the landing anew on each fall.
vec3 scatter(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

void vertex() {
	vec2 cell = floor(origin / 20.0) - 1.0 + vec2(INSTANCE_ID % columns, INSTANCE_ID / columns);
	vec3 rhythm = scatter(vec3(cell, 7.0));
	float cycle = seconds / (snow ? 3.8 + rhythm.x * 2.0 : 0.72 + rhythm.x * 0.32) + rhythm.y;
	vec3 drop = scatter(vec3(cell, floor(cycle)));
	float phase = fract(cycle);
	float landing = snow ? 0.72 : 0.79;
	impact = (phase - landing) / (1.0 - landing);
	float density = cinders ? 0.25 : (snow ? 0.56 : mix(0.56, 1.0, storm));
	float opacity = smoothstep(0.0, 0.14, strength * (density + 0.07) - drop.z);
	vec2 pos = floor((cell + drop.xy) * 20.0) - origin;
	vec2 size = vec2(0.0);
	vec3 tint = snow ? vec3(0.94, 0.98, 1.0) : vec3(0.73, 0.88, 0.98);
	if (ground == (phase >= landing) && opacity > 0.0) {
		if (ground) {
			size = vec2(9.0, 7.0);
			pos += 0.5;
			tint = vec3(0.9, 0.97, 1.0);
			opacity *= 1.0 - smoothstep(0.32, 1.0, impact);
		} else {
			float remaining = 1.0 - phase / landing;
			float height = remaining * (snow ? 128.0 : 210.0);
			pos.y -= height;
			opacity *= smoothstep(0.0, 0.09, phase) * (0.55 + 0.45 * rhythm.z);
			if (snow) {
				float sway = sin(seconds * (1.3 + rhythm.x * 0.6) + rhythm.y * TAU);
				pos.x -= height * (0.25 + 0.04 * breeze) + sway * min(6.0, height * 0.38);
				size = cinders ? vec2(9.0) : vec2(rhythm.z < 0.45 ? 1.0 : (rhythm.z < 0.85 ? 2.0 : 3.0));
				pos = floor(pos) + fract(size * 0.5);
			} else {
				float slope = mix(0.15, 0.28, storm) + 0.018 * breeze + gale * 0.46;
				size = vec2(1.0, mix(6.0, 9.0, storm) + rhythm.z * 5.0);
				pos.x -= (height + (1.0 - UV.y) * size.y) * slope;
				pos.y -= size.y * 0.5;
			}
		}
	}
	if (cinders) {
		float flicker = 0.5 + 0.5 * sin(seconds * 6.0 + rhythm.x * 17.0);
		tint = mix(vec3(0.89, 0.23, 0.12), vec3(1.0, 0.78, 0.53), flicker);
		opacity *= 0.52 + 0.48 * flicker;
	}
	pixel = (UV - 0.5) * size;
	VERTEX = pos + pixel;
	COLOR = vec4(tint, opacity);
}

void fragment() {
	vec2 p = abs(pixel);
	if (cinders) {
		float d = length(pixel);
		if (d > 0.6) {
			COLOR.rgb = vec3(1.0, 0.32, 0.12);
			COLOR.a *= 0.28 * (1.0 - smoothstep(0.6, 4.5, d));
		}
	} else if (ground) {
		// A bright contact, then a short crown of spray or a soft patch of snow.
		float spread = floor(1.5 + impact * 3.4);
		float lift = floor(3.2 * sin(PI * impact));
		bool speck = abs(p.x - spread) < 0.5 && abs(pixel.y + lift) < 0.5;
		bool base = p.y < 0.5 && p.x <= (snow ? 1.5 : spread - 0.5);
		if (!base && !(speck && (!snow || impact < 0.22))) {
			discard;
		}
		if (base && !snow) {
			COLOR.a *= 1.0 - 0.7 * impact;
		}
	} else if (snow) {
		if (p.x + p.y > 1.6) {
			discard;
		}
	} else {
		COLOR.a *= 0.12 + 0.7 * UV.y;
	}
}
