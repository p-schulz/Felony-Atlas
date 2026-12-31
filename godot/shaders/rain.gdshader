// Rain streaks (thin faces) around the view; where they are: fall.gdshaderinc.
// VERTEX is a random seed in 0..1, UV.x the corner (1: the tail, 2: the
// other side), UV.y the share of the drops.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "color.gdshaderinc"
#include "fall.gdshaderinc"
#include "drops_light.gdshaderinc"
uniform vec2 wind = vec2(1.5, 0.8);
uniform float speed = 9.0;
uniform float len = 0.7;
uniform float amount = 1.0;
uniform vec3 tint = vec3(0.6);
uniform float opacity = 0.35;
uniform float width = 0.0048;
varying float v_a;
varying float v_side;
varying flat vec3 v_lit;
void vertex() {
	vec3 s = VERTEX;
	float tail = mod(UV.x, 2.0);
	v_side = UV.x > 1.5 ? 1.0 : -1.0;
	float pace = 0.8 + 0.4 * fract(s.x * 7.13 + s.z * 3.7), sp = speed * pace, share;
	vec3 p = falling(s, pace, vec2(0.0), share);
	vec3 q = p - vec3(wind.x, -sp, wind.y) * (len / sp) * (0.6 + 0.8 * fract(s.y * 17.7));
	// Curtains of rain drift through the picture.
	vec2 g = p.xz * 0.16 - drift * 0.08;
	float gust = 0.75 + 0.3 * sin(g.x + 1.7 * sin(g.y * 0.6)) + 0.25 * sin(g.y * 1.3 - g.x * 0.4);
	vec4 a = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0), b = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0), c = mix(a, b, tail);
	// Never thinner than a pixel, but fainter instead.
	vec2 dir = (b.xy / max(b.w, 0.1) - a.xy / max(a.w, 0.1)) * VIEWPORT_SIZE;
	dir = length(dir) > 1e-3 ? normalize(dir) : vec2(0.0, 1.0);
	float w = width * (0.6 + 0.9 * fract(s.z * 23.3)) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / max(c.w, 0.1), wide = clamp(w, 1.0, 3.6);
	c.xy += vec2(-dir.y, dir.x) * v_side * wide / VIEWPORT_SIZE * c.w;
	v_a = (1.0 - tail) * share * gust * clamp(w / wide, 0.35, 1.0) * smoothstep(0.5, 4.0, c.w);
	// Most drops are beside the picture: those need no light.
	vec2 low = min(a.xy / max(a.w, 0.3), b.xy / max(b.w, 0.3)), high = max(a.xy / max(a.w, 0.3), b.xy / max(b.w, 0.3));
	bool off = UV.y > amount || min(a.w, b.w) < 0.3 || any(greaterThan(low, vec2(1.03))) || any(lessThan(high, vec2(-1.03)));
	v_lit = vec3(0.0);
	if (!off && share >= 0.01) v_lit = lamplight(p, INV_VIEW_MATRIX[3].xyz);
	float seen = shown(v_lit);
	v_a *= seen;
	// The same for all four corners: with only some of them gone, a drop becomes a sliver across the whole picture.
	off = off || share * gust * seen < 0.002;
	POSITION = off ? vec4(2.0, 2.0, 2.0, 1.0) : c;
}
void fragment() { ALBEDO = to_output(tint + v_lit); ALPHA = clamp(opacity * v_a * 1.15 * (1.0 - v_side * v_side * 0.8), 0.0, 1.0); }
