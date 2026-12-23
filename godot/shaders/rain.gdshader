// Rain streaks (thin faces) in a box around the view. The drops stay fixed in the world and wrap
// around the box, so moving the camera does not drag the rain along.
// VERTEX is a random seed in 0..1, UV.x the corner (1: the tail, 2: the
// other side), UV.y the share of the drops.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "color.gdshaderinc"
uniform vec3 center;
uniform vec3 box = vec3(60.0, 40.0, 60.0);
uniform vec2 wind = vec2(1.5, 0.8);
uniform float clock = 0.0;
uniform float speed = 9.0;
uniform float len = 0.7;
uniform float amount = 1.0;
uniform vec3 tint = vec3(0.6);
uniform float opacity = 0.35;
uniform float width = 0.0065;
varying float v_a;
varying float v_side;
void vertex() {
	vec3 s = VERTEX;
	float tail = mod(UV.x, 2.0);
	v_side = UV.x > 1.5 ? 1.0 : -1.0;
	float sp = speed * (0.8 + 0.4 * fract(s.x * 7.13 + s.z * 3.7));
	vec3 p;
	p.xz = center.xz + mod(s.xz * box.xz + wind * clock - center.xz, box.xz) - box.xz * 0.5;
	p.y = center.y - box.y * 0.15 + mod(s.y * box.y - sp * clock, box.y);
	vec3 q = p - vec3(wind.x, -sp, wind.y) * (len / sp) * (0.6 + 0.8 * fract(s.y * 17.7));
	vec2 e = abs(p.xz - center.xz) / box.xz;
	// Curtains of rain drift through the picture.
	vec2 g = p.xz * 0.16 - wind * clock * 0.5;
	float gust = 0.75 + 0.3 * sin(g.x + 1.7 * sin(g.y * 0.6)) + 0.25 * sin(g.y * 1.3 - g.x * 0.4);
	vec4 a = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0), b = PROJECTION_MATRIX * VIEW_MATRIX * vec4(q, 1.0), c = mix(a, b, tail);
	// Never thinner than a pixel, but fainter instead.
	vec2 dir = (b.xy / max(b.w, 0.1) - a.xy / max(a.w, 0.1)) * VIEWPORT_SIZE;
	dir = length(dir) > 1e-3 ? normalize(dir) : vec2(0.0, 1.0);
	float w = width * (0.6 + 0.9 * fract(s.z * 23.3)) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y / max(c.w, 0.1), wide = clamp(w, 1.1, 5.0);
	c.xy += vec2(-dir.y, dir.x) * v_side * wide / VIEWPORT_SIZE * c.w;
	v_a = (1.0 - tail) * (1.0 - smoothstep(0.32, 0.5, max(e.x, e.y))) * gust * clamp(w / wide, 0.35, 1.0) * smoothstep(0.5, 4.0, c.w);
	POSITION = UV.y > amount || min(a.w, b.w) < 0.3 ? vec4(2.0, 2.0, 2.0, 1.0) : c;
}
void fragment() { ALBEDO = to_output(tint); ALPHA = clamp(opacity * v_a * 1.15 * (1.0 - v_side * v_side * 0.8), 0.0, 1.0); }
