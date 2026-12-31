// Falling snow: soft flakes (points) drifting down; where they are: fall.gdshaderinc.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "color.gdshaderinc"
#include "fall.gdshaderinc"
#include "drops_light.gdshaderinc"
uniform vec2 wind = vec2(0.8, 0.4);
uniform float clock = 0.0;
uniform float amount = 1.0;
uniform float size = 0.1;
uniform vec3 tint = vec3(1.0);
uniform float opacity = 0.9;
varying float v_a;
varying flat vec3 v_flake;     // seed, softness, light
varying flat vec3 v_lit;
void vertex() {
	vec3 s = VERTEX;
	float pace = 0.7 + 0.6 * fract(s.x * 13.1 + s.z * 7.7), share;
	float sway = sin(clock * (0.8 + s.y) + s.x * 40.0) * 0.6, big = fract(s.z * 31.7);
	big = 0.45 + 0.6 * big + 1.3 * pow(big, 12.0);          // now and then a whole clump
	vec3 p = falling(s, pace, vec2(sway, -sway * 0.6), share);
	// Gusts carry them off in swirls.
	vec2 g = p.xz * 0.11 - drift * 0.03;
	p.xz += length(wind) * 0.35 * vec2(sin(g.y * 2.1 + clock * 0.7), cos(g.x * 1.7 - clock * 0.6));
	v_a = share;
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	// Most flakes are beside the picture, with all of their width: those need no light.
	float rim = clip.w * 1.03 + size * big * 0.5 * abs(PROJECTION_MATRIX[1][1]) * max(1.0, VIEWPORT_SIZE.y / VIEWPORT_SIZE.x);
	bool off = UV.y > amount || clip.w < 0.0 || max(abs(clip.x), abs(clip.y)) > rim;
	v_lit = vec3(0.0);
	if (!off && share >= 0.01 && clip.w >= 0.3) v_lit = lamplight(p, INV_VIEW_MATRIX[3].xyz);
	v_a *= shown(v_lit);
	POSITION = off || v_a < 0.002 ? vec4(2.0, 2.0, 2.0, 1.0) : clip;
	POINT_SIZE = max(1.5, size * (fine < 1.0 ? 0.6 : 1.0) * big * 0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) / clip.w);
	// Close to the eye they blur.
	v_flake = vec3(fract(s.x * 91.7) * 6.28, 1.0 - smoothstep(5.0, 16.0, clip.w), 0.78 + 0.34 * fract(s.y * 57.3));
	v_a *= mix(1.0, 0.35, v_flake.y) * smoothstep(0.5, 3.0, clip.w);
	v_a = min(v_a, 1.0);
}
void fragment() {
	vec2 q = POINT_COORD - 0.5;
	float r = length(q), w = atan(q.y, q.x) + v_flake.x;
	r *= 1.0 + 0.14 * sin(w * 2.0) + 0.09 * sin(w * 3.0 + v_flake.x * 2.0) + 0.04 * sin(w * 5.0);       // ragged, not round
	ALBEDO = to_output((tint + v_lit) * v_flake.z);
	ALPHA = opacity * v_a * (1.0 - smoothstep(mix(0.1, 0.0, v_flake.y), 0.44, r));
}
