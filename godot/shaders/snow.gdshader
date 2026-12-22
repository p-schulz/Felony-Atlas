// Falling snow: soft flakes (points) drifting down in a box around the view, like the rain.
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
#include "color.gdshaderinc"
uniform vec3 center;
uniform vec3 box = vec3(60.0, 40.0, 60.0);
uniform vec2 wind = vec2(0.8, 0.4);
uniform float clock = 0.0;
uniform float speed = 1.3;
uniform float amount = 1.0;
uniform float size = 0.09;
uniform vec3 tint = vec3(1.0);
uniform float opacity = 0.9;
varying float v_a;
void vertex() {
	vec3 s = VERTEX;
	float sp = speed * (0.7 + 0.6 * fract(s.x * 13.1 + s.z * 7.7));
	float sway = sin(clock * (0.8 + s.y) + s.x * 40.0) * 0.6;
	vec3 p;
	p.xz = center.xz + mod(s.xz * box.xz + wind * clock + vec2(sway, -sway * 0.6) - center.xz, box.xz) - box.xz * 0.5;
	p.y = center.y - box.y * 0.15 + mod(s.y * box.y - sp * clock, box.y);
	vec2 e = abs(p.xz - center.xz) / box.xz;
	v_a = 1.0 - smoothstep(0.32, 0.5, max(e.x, e.y));
	vec4 clip = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
	POSITION = UV.y > amount ? vec4(2.0, 2.0, 2.0, 1.0) : clip;
	POINT_SIZE = max(1.5, size * (0.6 + 0.8 * fract(s.z * 31.7)) * 0.5 * VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) / clip.w);
}
void fragment() { ALBEDO = to_output(tint); ALPHA = opacity * v_a * (1.0 - smoothstep(0.25, 0.5, length(POINT_COORD - 0.5))); }
