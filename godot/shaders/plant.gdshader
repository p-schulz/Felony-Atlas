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
		if (!needles && !herb && t.b < 0.5 && fract(t.g * 7.0 + v_tree.z * 3.7) < season.w * 1.05) discard;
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
		if (wood || t.b > 0.5 && !blossom) {
			float a = texture(wx_noise, vec2(UV.x * 0.5, UV.y * 0.11) + v_tree.x).r, b = texture(wx_noise, vec2(UV.x * 0.23, UV.y * 0.6) + v_tree.x * 3.0).r;
			albedo = BARK[kind] * (0.55 + 0.9 * a);
			if (wood && kind == 2) albedo = mix(albedo, vec3(0.03, 0.028, 0.026), smoothstep(0.60, 0.68, b));                    // the marks of a birch
			if (wood && kind == 1) albedo = mix(albedo, vec3(0.42, 0.40, 0.28), smoothstep(0.5, 0.56, texture(wx_noise, vec2(UV.x * 0.4, UV.y * 0.3) + v_tree.x).r));   // plates that came off a plane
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
		wx_surface(albedo, rough, metal, n, v_pos.xyz, wood ? n.y : clamp(n.y * 1.15, 0.0, 1.0), 0.6, 0.0, 0.0, wood ? 0.7 : 0.85, -1.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		SPECULAR = wood ? 0.2 : 0.35;
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART);
	}
}
