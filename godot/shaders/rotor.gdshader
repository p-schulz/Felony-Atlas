// The disc of a turning rotor: a grey shimmer with streaks.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "light.gdshaderinc"
uniform float speed = 0.0;         // 0 .. 1
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p), a = atan(p.y, p.x);
	float streak = 0.5 + 0.5 * sin(a * 3.0 - TIME * 17.0);
	ALBEDO = to_output(lx_sky * 0.6 + vec3(0.02));
	ALPHA = lx_semantic > 0.5 ? 0.0 : speed * (0.22 + 0.34 * streak * streak) * smoothstep(1.0, 0.96, r) * smoothstep(0.04, 0.12, r) * (0.7 + 0.5 * smoothstep(0.8, 0.95, r));
}
