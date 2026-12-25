// What leaves the chimneys: puffs that rise, drift and thin out (works.gd). All motion is made here.
// INSTANCE_CUSTOM: phase, radius of the mouth, steam (white) or smoke, height it reaches.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "color.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 light = vec3(1.0);
uniform vec2 wind = vec2(0.8, 0.35);
varying vec2 v_seed;
varying float v_age;
varying float v_steam;
void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float age = fract(TIME / (7.0 + c.w * 0.14) + c.x), r = c.y * (1.0 + 3.4 * age) + age * 1.2;
	vec3 at = MODEL_MATRIX[3].xyz + vec3(wind.x, 0.0, wind.y) * c.w * 0.75 * age * (0.4 + age) + vec3(0.0, c.w * (1.0 - pow(1.0 - age, 1.7)) + c.y * 0.4, 0.0);
	v_seed = vec2(c.x * 7.3, c.x * 3.1 + c.y); v_age = age; v_steam = c.z;
	float a = c.x * TAU * 3.0 + age * 0.9;
	vec2 p = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz * 2.0 * r;
	vec4 q = VIEW_MATRIX * vec4(at, 1.0);
	q.xy += p;
	POSITION = PROJECTION_MATRIX * q;
}
void fragment() {
	vec2 u = UV - 0.5;
	float n = texture(noise, UV * 0.35 + v_seed).r * 0.65 + texture(noise, UV * 0.9 + v_seed.yx - TIME * 0.01).r * 0.35;
	float body = smoothstep(0.5, 0.12, length(u) + (n - 0.5) * 0.5);
	float shade = 0.72 + 0.28 * smoothstep(-0.4, 0.4, -u.y) + (n - 0.5) * 0.3;
	ALBEDO = to_output(light * mix(vec3(0.3, 0.29, 0.28), vec3(0.93, 0.95, 0.97), v_steam) * shade);
	ALPHA = body * smoothstep(0.0, 0.06, v_age) * pow(1.0 - v_age, 1.4) * mix(0.42, 0.62, v_steam);
}
