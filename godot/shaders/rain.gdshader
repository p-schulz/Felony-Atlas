// Rain streaks (lines) in a box around the view. The drops stay fixed in the world and wrap
// around the box, so moving the camera does not drag the rain along.
// VERTEX is a random seed in 0..1, UV.x the tip of the streak, UV.y the share of the drops.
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
varying float v_a;
void vertex() {
	vec3 s = VERTEX;
	float sp = speed * (0.8 + 0.4 * fract(s.x * 7.13 + s.z * 3.7));
	vec3 p;
	p.xz = center.xz + mod(s.xz * box.xz + wind * clock - center.xz, box.xz) - box.xz * 0.5;
	p.y = center.y - box.y * 0.15 + mod(s.y * box.y - sp * clock, box.y);
	p -= vec3(wind.x, -sp, wind.y) * (len / sp) * UV.x;
	vec2 e = abs(p.xz - center.xz) / box.xz;
	v_a = (1.0 - UV.x) * (1.0 - smoothstep(0.32, 0.5, max(e.x, e.y)));
	POSITION = UV.y > amount ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() { ALBEDO = to_output(tint); ALPHA = opacity * v_a; }
