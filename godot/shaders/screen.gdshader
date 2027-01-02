// The finished picture: the colour grade of web/src/post.js (cool haze by day; teal shadows,
// warm lights and a deep vignette at night) and the retro pixel style of web/src/lighting.js.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D soft : hint_screen_texture, repeat_disable, filter_linear;
uniform float grade = 1.0;
uniform float grit = 0.0;      // the gritty style: brown days, violet nights
uniform float snow = 0.0;      // how much of it lies: that is white, not straw
uniform float night = 0.0;
uniform float veil = 0.03;     // stands in for the widest rings of the original's bloom at night
uniform float retro = 0.0;     // pixel size, 0 off
uniform float contrast = 1.0;  // the player's own choice, after the grade
uniform float saturation = 1.0;
uniform float rays = 0.0;      // light shafts of a low sun, which is at sun_at in the picture
uniform vec2 sun_at = vec2(0.5);
uniform float drain = 0.0;     // low health: the colour goes, red last
uniform float drunk = 0.0;     // everything twice, and nothing keeps still
uniform float sway = 1.0;      // 0: only twice, for those who switched the shaking off
uniform float survey = 0.0;    // the city as the Atlas sees it: outlines, and what is in them does not matter
uniform float plate = 0.0;      // the other two hands of Nocturne (World.deco_style): 1 black and white, 2 gouache
uniform float brightness = 1.0; // lifts the dark more than the light
#include "ink.gdshaderinc"
const float LEVELS = 14.0;

vec3 tone(vec3 s) {
	s = pow(max(s, 0.0), vec3(1.0 / brightness));
	s = clamp((s - 0.42) * contrast + 0.42, 0.0, 1.0);
	return max(mix(vec3(dot(s, vec3(0.2126, 0.7152, 0.0722))), s, saturation), 0.0);
}

float bayer(ivec2 p) {
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.x & 3) + (p.y & 3) * 4]) + 0.5) / 16.0;
}
void fragment() {
	vec2 uv = SCREEN_UV, px = uv / SCREEN_PIXEL_SIZE;
	if (retro > 0.5) uv = (floor(px / retro) + 0.5) * retro * SCREEN_PIXEL_SIZE;
	if (drunk > 0.0) uv = (uv - 0.5) * (1.0 - 0.03 * drunk) + 0.5 + vec2(sin(uv.y * 7.0 + TIME * 1.3), cos(uv.x * 6.0 + TIME)) * 0.007 * drunk * sway;
	vec3 s = textureLod(screen, uv, 0.0).rgb;
	if (drunk > 0.0) {
		// The second picture drifts round the first, and what is far from the middle runs.
		vec2 two = vec2(0.011 + 0.006 * sin(TIME * 0.8) * sway, 0.005 * sin(TIME * 0.55) * sway) * drunk, out_ = (uv - 0.5) * 0.02 * drunk;
		vec3 b = textureLod(screen, uv + two, 0.0).rgb * 0.4 + textureLod(screen, uv - two * 0.7, 0.0).rgb * 0.2;
		b += (textureLod(screen, uv - out_, 0.0).rgb + textureLod(screen, uv - out_ * 2.0, 0.0).rgb) * 0.2;
		s = mix(s, b, 0.62 * min(1.0, drunk * 1.6)) * mix(vec3(1.0), vec3(1.05, 1.01, 0.93), drunk);
	}
	// While it turns, ink runs into the dark places first, from the corners inwards; its edge is wet and black.
	vec3 pen = vec3(0.0); float turned = 0.0, wet = 0.0;
	if (ink > 0.0) {
		pen = tone(inked(soft, uv, SCREEN_PIXEL_SIZE, night));
		vec2 q = uv - 0.5, at = px / ink_px;
		float when = 0.50 * sqrt(clamp(dot(s, vec3(0.30, 0.59, 0.11)), 0.0, 1.0)) + 0.24 * (1.0 - 2.0 * dot(q, q)) + 0.20 * ink_noise(at / 70.0) + 0.06 * ink_noise(at / 9.0);
		float now = ink * 1.12 - 0.06 - when;
		turned = ink >= 1.0 ? 1.0 : smoothstep(-0.012, 0.012, now);
		wet = ink >= 1.0 ? 0.0 : (1.0 - smoothstep(0.0, 0.11, now)) * smoothstep(-0.03, 0.0, now);
	}
	if (retro > 0.5) {
		s = clamp(mix(vec3(dot(s, vec3(0.299, 0.587, 0.114))), s, 1.35) * 1.04 - 0.02, 0.0, 1.0);
		s = tone(s);
		s += (bayer(ivec2(px / retro)) - 0.5) * 0.6 / LEVELS;
		s = floor(s * LEVELS + 0.5) / LEVELS;
	} else if (grade > 0.5 && grit > 0.5) {
		float n = night, d = 1.0 - night, l = dot(s, vec3(0.2126, 0.7152, 0.0722));
		// By day dust: shade turns brown, light turns to straw, colours step back.
		vec3 day = mix(vec3(l), s, 0.80) * mix(vec3(1.02, 0.95, 0.88), mix(vec3(1.07, 1.0, 0.86), vec3(1.0, 1.0, 1.03), snow), smoothstep(0.1, 0.7, l));
		day = mix(day, smoothstep(0.0, 1.0, day), 0.42);
		// At night violet in the dark and amber in the light. Black is never quite black.
		vec3 dusk = mix(vec3(l), s, 1.12) * mix(vec3(0.92, 0.90, 1.22), vec3(1.10, 1.0, 0.80), smoothstep(0.10, 0.55, l));
		dusk += vec3(0.030, 0.018, 0.052) * pow(1.0 - l, 4.0);
		dusk += veil * vec3(0.9, 0.7, 0.75) * (1.0 - dusk) * 0.4;
		s = day * d + dusk * n;
		s *= 1.0 - (0.16 * d + 0.30 * n) * smoothstep(0.36, 0.86, distance(uv, vec2(0.5)));
	} else if (grade > 0.5) {
		float n = night, d = 1.0 - night, l = dot(s, vec3(0.2126, 0.7152, 0.0722));
		s += n * veil * vec3(1.1, 1.0, 0.75) * (1.0 - s);
		s *= mix(vec3(1.0), vec3(0.95, 0.99, 1.06), d);
		s = mix(s, vec3(0.64, 0.71, 0.80), d * 0.14 * (1.0 - 0.7 * l));
		s *= mix(vec3(1.0), mix(vec3(0.80, 0.97, 1.10), vec3(1.10, 1.0, 0.86), smoothstep(0.12, 0.75, l)), n);
		s = (s - 0.5) * (1.0 - 0.07 * d + 0.16 * n) + 0.5;
		l = dot(s, vec3(0.2126, 0.7152, 0.0722));
		s = mix(vec3(l), s, 1.0 - 0.14 * d + 0.22 * n);
		s *= 1.0 - (0.05 * d + 0.42 * n) * smoothstep(0.32, 0.82, distance(uv, vec2(0.5)));
	}
	if (rays > 0.01 && ink < 1.0) {
		// What is bright toward the sun reaches this far, unless a house is in between.
		vec2 way = (sun_at - uv) / 18.0 * 0.85;
		float sum = 0.0, w = 1.0, at = fract(sin(dot(px, vec2(12.9898, 78.233))) * 43758.5453);
		for (int i = 0; i < 18; i++) {
			vec2 q = uv + way * (float(i) + at);
			if (q == clamp(q, vec2(0.0), vec2(1.0))) sum += w * smoothstep(0.62, 1.0, dot(textureLod(screen, q, 0.0).rgb, vec3(0.45, 0.45, 0.1)));
			w *= 0.94;
		}
		s += vec3(1.0, 0.72, 0.42) * sum * 0.045 * rays * (1.0 - s);
	}
	if (retro < 0.5) s = tone(s);
	if (plate > 0.5) {
		// Board and airbrush: the spray shows as specks wherever it is neither black nor white, and it stays where it is.
		vec2 q = floor(px / max(1.0, ink_px));
		float l = dot(s, vec3(0.30, 0.59, 0.11)), spray = fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453) - 0.5, board = ink_noise(q / 2.6) - 0.5;
		if (plate < 1.5) {
			l = max(l, 0.85 * max(s.r, max(s.g, s.b)) - 0.05);                 // a red light is a light
			l = smoothstep(0.02, 0.72, l);
			l += (spray * 0.26 + board * 0.12) * sqrt(max(l * (1.0 - l), 0.0));
			s = vec3(clamp(l, 0.0, 1.0)) * vec3(0.975, 0.97, 0.95) + vec3(0.012, 0.012, 0.014);
		} else s = max(s * (1.0 + (spray * 0.20 + board * 0.20) * (1.0 - smoothstep(0.45, 0.9, l))) + vec3(0.010, 0.007, 0.016), 0.0);
	}
	s = mix(mix(s, pen, turned), vec3(0.027, 0.024, 0.039), wet);
	if (drain > 0.0) {
		float l = dot(s, vec3(0.2126, 0.7152, 0.0722)), red = clamp((s.r - max(s.g, s.b)) * 3.0, 0.0, 1.0);
		s = mix(s, vec3(l) * vec3(1.03, 0.99, 0.98), drain * 0.85 * (1.0 - 0.6 * red));
	}
	if (survey > 0.0) {
		vec3 w = vec3(0.30, 0.59, 0.11);
		vec2 e = SCREEN_PIXEL_SIZE * 1.5;
		float l = dot(s, w);
		float gx = dot(textureLod(screen, uv + vec2(e.x, 0.0), 0.0).rgb - textureLod(screen, uv - vec2(e.x, 0.0), 0.0).rgb, w);
		float gy = dot(textureLod(screen, uv + vec2(0.0, e.y), 0.0).rgb - textureLod(screen, uv - vec2(0.0, e.y), 0.0).rgb, w);
		float edge = smoothstep(0.05, 0.32, length(vec2(gx, gy)));
		vec3 plan = vec3(0.035, 0.075, 0.095) + l * vec3(0.20, 0.36, 0.40) + edge * vec3(0.32, 0.72, 0.74);
		// What is really red or orange stays so: brake lights, sirens, the jacket.
		plan = mix(plan, s, 0.75 * smoothstep(0.28, 0.45, s.r - max(s.g, s.b)) * smoothstep(0.5, 0.7, s.r));
		s = mix(s, plan, survey * 0.88);
	}
	COLOR = vec4(clamp(s, 0.0, 1.0), 1.0);
}
