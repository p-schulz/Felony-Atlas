// The wake of a boat (scripts/game/boats.gd). UV.x: -1 .. 1 across, UV.y: age 0 .. 1; COLOR.a: how
// strong it was when the boat went through.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 v_world;
void vertex() { v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (lx_semantic > 0.5) discard;
	float n = texture(noise, v_world.xz * 0.22).r * 0.6 + texture(noise, v_world.xz * 0.61 + vec2(TIME * 0.02, 0.0)).r * 0.4;
	float u = abs(UV.x), age = UV.y;
	// Two crests that run outward, and churned water behind the engine.
	float crest = smoothstep(0.62, 0.86, u) * smoothstep(1.0, 0.9, u);
	float churn = smoothstep(0.55 - 0.2 * age, 0.0, u) * (1.0 - smoothstep(0.0, 0.55, age));
	float a = max(crest * 0.75, churn) * (1.0 - age) * COLOR.a;
	ALPHA = clamp(smoothstep(0.62 - 0.5 * a, 1.0 - 0.5 * a, n + a * 0.45) * 1.3, 0.0, 0.9) * step(0.02, a);
	ALBEDO = to_output(vec3(0.86, 0.92, 0.95) * hemisphere(vec3(0.0, 1.0, 0.0)));
}
