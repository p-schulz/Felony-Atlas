// Trees and shrubs (scripts/world/plants.gd). The sheet holds data, not colours: r light, g the
// number of a leaf, b wood, a cut-out. INSTANCE_CUSTOM: a number per tree, its kind / 16, how burnt.
shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 class_colour = vec3(0.147, 0.27, 0.017);
uniform vec4 season = vec4(0.0);           // blossom, young leaves, autumn, bare
uniform vec4 you = vec4(0.0);              // the player (w: how wide a crown opens above them)

varying flat vec4 v_tree;                  // number, kind, number of the twig, wood
varying vec4 v_pos;                        // world position, how far out in the crown
varying vec3 v_n;
varying flat float v_turn;                 // units of UV.x round the trunk
varying float v_foot;                      // m above its foot

const vec3 GREEN[13] = { vec3(0.125, 0.235, 0.045), vec3(0.165, 0.265, 0.060), vec3(0.200, 0.310, 0.070), vec3(0.115, 0.220, 0.050), vec3(0.120, 0.195, 0.040),
	vec3(0.135, 0.215, 0.055), vec3(0.035, 0.105, 0.052), vec3(0.075, 0.150, 0.075), vec3(0.120, 0.210, 0.045),
	vec3(0.085, 0.175, 0.045), vec3(0.130, 0.260, 0.045), vec3(0.200, 0.270, 0.075), vec3(0.165, 0.260, 0.065) };
const vec3 AUTUMN[13] = { vec3(0.56, 0.38, 0.04), vec3(0.50, 0.24, 0.05), vec3(0.68, 0.46, 0.03), vec3(0.62, 0.44, 0.05), vec3(0.36, 0.17, 0.05),
	vec3(0.52, 0.11, 0.04), vec3(0.0), vec3(0.0), vec3(0.42, 0.16, 0.05),
	vec3(0.40, 0.20, 0.05), vec3(0.34, 0.17, 0.05), vec3(0.42, 0.33, 0.14), vec3(0.38, 0.29, 0.12) };
// Blossoms: every group of bushes has its colour, a meadow a mix.
const vec3 BLOSSOM[6] = { vec3(0.70, 0.10, 0.28), vec3(0.78, 0.74, 0.70), vec3(0.42, 0.16, 0.55), vec3(0.78, 0.52, 0.04), vec3(0.62, 0.05, 0.05), vec3(0.24, 0.28, 0.72) };
const vec3 BARK[13] = { vec3(0.110, 0.090, 0.070), vec3(0.270, 0.260, 0.190), vec3(0.620, 0.610, 0.570), vec3(0.170, 0.155, 0.120), vec3(0.090, 0.070, 0.052),
	vec3(0.120, 0.060, 0.048), vec3(0.095, 0.066, 0.050), vec3(0.260, 0.120, 0.062), vec3(0.100, 0.076, 0.055),
	vec3(0.100, 0.076, 0.055), vec3(0.09, 0.07, 0.04), vec3(0.09, 0.07, 0.04), vec3(0.09, 0.07, 0.04) };

void vertex() {
	v_tree = vec4(INSTANCE_CUSTOM.x, floor(INSTANCE_CUSTOM.y * 16.0 + 0.5) + 0.9 * clamp(INSTANCE_CUSTOM.z, 0.0, 1.0), COLOR.r, step(0.9, COLOR.b));
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The wind: whole trees lean a little, twigs flutter.
	float w = (0.35 + 0.65 * wx_rain) * COLOR.a, f = 6.28 * v_tree.x;
	vec3 sway = vec3(sin(wx_time * 0.9 + p.x * 0.05 + f), 0.0, cos(wx_time * 0.7 + p.z * 0.05 + f)) * 0.10 * w;
	if (v_tree.w < 0.5) sway += vec3(sin(wx_time * 2.7 + 40.0 * COLOR.r), 0.5 * sin(wx_time * 3.4 + 70.0 * COLOR.r), cos(wx_time * 2.3 + 55.0 * COLOR.r)) * 0.035 * (0.5 + wx_rain) * (fract(UV.y * 3.0) > 0.98 ? 0.2 : 1.0);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(sway, 0.0)).xyz;
	v_pos = vec4(p + sway, COLOR.g);
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_turn = floor(COLOR.r * 32.0 + 0.5); v_foot = p.y - MODEL_MATRIX[3].y;
}

float chance(vec2 c) { return fract(52.9829 * fract(dot(mod(c, 289.0), vec2(0.06711, 0.00584)) + v_tree.x * 7.13)); }
// Noise that closes round the trunk after `round_` cells.
float knots(vec2 p, float round_) {
	vec2 c = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(c.x, round_), x1 = mod(c.x + 1.0, round_);
	return mix(mix(chance(vec2(x0, c.y)), chance(vec2(x1, c.y)), f.x), mix(chance(vec2(x0, c.y + 1.0)), chance(vec2(x1, c.y + 1.0)), f.x), f.y);
}
// uv: once round the trunk is v_turn whole units of about half a metre (an older library does not tell: 1); m along it.
vec3 bark(int kind, vec2 uv, vec3 n) {
	float turn = max(1.0, v_turn), wide = max(fwidth(uv.x), fwidth(uv.y)), near = 1.0 - smoothstep(0.03, 0.12, wide);
	vec3 c = BARK[kind];
	// Blotches of a hand's size, and grain.
	float blot = knots(uv * vec2(3.0, 1.7), turn * 3.0), grain = knots(uv * vec2(24.0, 14.0), turn * 24.0);
	if (kind == 2) {
		// Birch: white, with short dark lines across and black scars where branches were.
		float across = knots(uv * vec2(4.0, 26.0), turn * 4.0), scar = knots(uv * vec2(3.0, 5.0) + vec2(0.0, 40.0), turn * 3.0);
		c *= 0.86 + 0.2 * blot;
		c = mix(c, vec3(0.055, 0.050, 0.046), smoothstep(0.80, 0.90, across) * mix(0.35, 0.85, near));
		c = mix(c, vec3(0.040, 0.036, 0.034), smoothstep(0.86, 0.93, scar));
		return mix(c, vec3(0.10, 0.085, 0.07), smoothstep(1.1, 0.1, v_foot + 0.7 * blot) * 0.75);      // rough and dark at the foot
	}
	if (kind == 1) {
		// Plane: plates come off and leave yellow and olive spots.
		float plate = knots(uv * vec2(4.0, 3.0), turn * 4.0) * 0.7 + 0.3 * knots(uv * vec2(9.0, 7.0), turn * 9.0);
		c = mix(c * 0.72, c, smoothstep(0.36, 0.41, plate));
		c = mix(c, vec3(0.43, 0.41, 0.28), smoothstep(0.57, 0.61, plate));
		return c * mix(1.0, 0.86 + 0.28 * grain, near);
	}
	// The others: ridges along the trunk that wander and part, dark between them.
	float lines = kind == 4 || kind == 3 ? 5.0 : kind == 7 ? 4.0 : 7.0, long_ = kind == 7 ? 3.5 : 1.6;
	if (kind == 5) {       // cherry: smooth, with bands across
		float band = knots(uv * vec2(3.0, 18.0), turn * 3.0);
		return c * (0.85 + 0.3 * blot) * mix(1.0, 1.0 + 0.55 * smoothstep(0.62, 0.8, band), near);
	}
	float bend = knots(uv * vec2(2.0, 2.6), turn * 2.0), ridge = abs(fract(uv.x * lines + bend * 1.8) - 0.5) * 2.0;
	float gap = smoothstep(0.62, 0.92, ridge), cross_ = smoothstep(0.72, 0.86, knots(uv * vec2(lines, long_ * 4.0), turn * lines));
	float deep = max(gap, cross_ * 0.8);
	return c * (0.8 + 0.4 * blot) * mix(0.92, mix(1.22, 0.42, deep) * (0.88 + 0.24 * grain), near);
}
// Where the leaves were: thin side twigs, off the stem of the card and off each other. With the
// distance they get fewer and stay a pixel wide, so that a bare crown is a haze and not nothing.
bool brush(vec2 uv, vec2 px, float dice) {
	vec2 c = fract(uv * vec2(4.0, 3.0)), w = fwidth(uv) * vec2(4.0, 3.0);
	float x = abs(c.x - 0.5), up = 1.0 - c.y, wide = max(w.x, w.y);
	if (wide > 0.2) return fract(52.98 * fract(dot(floor(px), vec2(0.0671, 0.00584)))) < 0.22;
	float few = exp2(floor(max(0.0, log2(wide / 0.018)))), bend = texture(wx_noise, c * 0.35 + dice).r * 0.16;
	float A = 6.5 / few, B = 9.0 / few;
	float a = abs(fract((up - x * 0.75 + bend + step(0.5, c.x) * 0.07) * A) - 0.5) / A, b = abs(fract((up * 0.45 + x * 1.05 + bend * 1.3 + dice) * B) - 0.5) / B;
	return min(a, b * 1.25) < max(0.0036, wide * 0.5);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	int kind = int(v_tree.y + 0.01);
	float burnt = clamp((v_tree.y - float(kind)) / 0.9, 0.0, 1.0);
	bool wood = v_tree.w > 0.5, needles = kind == 6 || kind == 7, herb = kind >= 10, blossom = false;
	vec4 t = vec4(1.0);
	if (!wood) {
		t = texture(leaves, UV);
		if (t.a < 0.42) discard;
		// Leaves fall one by one, from the outer twigs first.
		blossom = (kind == 9 || kind == 12) && t.b > 0.2 && t.b < 0.6;
		if (blossom && season.z + season.w > 0.3 + 0.5 * v_tree.x) { if (kind == 9) blossom = false; else discard; }
		if (fract(t.g * 5.0 + v_tree.z * 2.3) < burnt * 0.75) discard;
		if (!needles && !herb && t.b < 0.5 && fract(t.g * 7.0 + v_tree.z * 3.7) < season.w * 1.05) {
			if (!brush(UV, FRAGCOORD.xy, v_tree.z) || burnt > 0.5) discard;
			t.b = 1.0; blossom = false;
		}
	}
	// The crown opens where it would hide the player.
	if (you.w > 0.0 && !IN_SHADOW_PASS) {
		vec3 p = (VIEW_MATRIX * vec4(you.xyz, 1.0)).xyz;
		float s = dot(VERTEX, p) / dot(p, p), d = length(VERTEX - p * s) / max(s, 0.05);
		if (s < 0.985) {
			float open = 1.0 - smoothstep(you.w * 0.55, you.w, d);
			int a = int(FRAGCOORD.x) & 3, b = int(FRAGCOORD.y) & 3, x = a ^ b;
			float grid = (float(((x & 1) << 3) | ((b & 1) << 2) | (x & 2) | ((b & 2) >> 1)) + 0.5) / 16.0;
			if (grid < open * 0.88) discard;
		}
	}
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize(v_n), albedo;
		float rough = 0.85, metal = 0.0;
		bool thin = !wood && !needles && t.b > 0.5 && !blossom;
		// A crown of thin twigs has no dark side: light and snow come through from above.
		if (thin) n = normalize(n + vec3(0.0, 1.6, 0.0));
		if (wood || t.b > 0.5 && !blossom) {
			if (wood) albedo = bark(kind, UV, n);
			else albedo = mix(BARK[kind], vec3(0.16, 0.13, 0.105), 0.55) * (0.75 + 0.5 * t.g);
		} else {
			float leaf = fract(t.g * 5.0 + v_tree.z);
			if (blossom) {
				float pick_ = kind == 9 ? v_tree.x : fract(v_tree.x * 6.0 + 0.35 * floor(leaf * 3.0));
				albedo = BLOSSOM[int(pick_ * 5.99)] * (0.3 + 0.85 * t.r) * mix(0.7, 1.15, leaf);
			} else {
			vec3 c = GREEN[kind] * mix(vec3(0.82, 0.88, 0.95), vec3(1.25, 1.10, 0.85), v_tree.x);
			c *= mix(vec3(0.85, 0.92, 0.9), vec3(1.25, 1.1, 0.8), leaf);
			if (!needles) {
				c = mix(c, c * vec3(1.45, 1.35, 0.8), season.y);
				// Every tree turns in its own time, and not all its leaves at once.
				float turned = smoothstep(0.0, 0.35, season.z * 1.35 - 0.6 * v_tree.x - 0.4 * leaf + 0.25 * v_pos.w - 0.1);
				c = mix(c, AUTUMN[kind] * mix(vec3(0.8, 0.65, 0.8), vec3(1.15, 1.2, 1.0), leaf), turned * step(0.001, season.z));
				if (kind == 5) c = mix(c, mix(vec3(0.72, 0.42, 0.50), vec3(0.86, 0.72, 0.76), leaf), season.x);
			}
			// Deeper in the crown it is dark.
			albedo = c * (0.35 + 0.85 * t.r) * mix(0.42, 1.12, smoothstep(0.2, 1.0, v_pos.w));
			}
			BACKLIGHT = to_output(albedo * 0.35);
			rough = 0.62;
		}
		albedo = mix(albedo, vec3(0.012, 0.011, 0.010), burnt);
		// On needles the snow lies in heaps on top, green shows between and below.
		float lie = needles && !wood ? (FRONT_FACING ? 1.0 : 0.3) * smoothstep(0.42, 0.56, texture(wx_noise, v_pos.xz * 0.55 + v_pos.y * 0.31).r + 0.12 * t.r) : thin ? smoothstep(0.38, 0.58, texture(wx_noise, vec2(v_pos.x + v_pos.z, v_pos.y) * 0.8).r) : 1.0;
		wx_surface(albedo, rough, metal, n, v_pos.xyz, wood ? n.y : clamp(n.y * 1.15, 0.0, 1.0) * lie, 0.6, 0.0, 0.0, wood ? 0.7 : 0.85, -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		SPECULAR = wood ? 0.2 : 0.35;
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART);
	}
}
