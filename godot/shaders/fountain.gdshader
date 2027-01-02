// The water of fountains (scripts/world/monuments.gd). All motion is made here; drops fall as drops do.
// INSTANCE_CUSTOM: r, up, out, drop. r >= 0: a ring as wide as that, water leaves it all round. Below
// zero: one stream, toward the middle of the basin, and -r is where it comes from (as an angle).
// UV: round the jet, and along the way (0 .. 1).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "light.gdshaderinc"
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float force = 1.0;
varying vec3 v_way;                // round, along, m of it
varying float v_kind;
varying vec3 v_n;
varying float v_seed;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float g = 9.8, up = c.y * force, v = sqrt(2.0 * g * up), down = max(c.w - c.y + up, 0.01), T = v / g + sqrt(2.0 * down / g), s = UV.y * T, a = UV.x * TAU;
	vec3 mid = MODEL_MATRIX[3].xyz;
	v_seed = fract(mid.x * 0.37 + mid.z * 0.73);
	float y = v * s - 0.5 * g * s * s, out_ = c.z * UV.y;
	vec3 p;
	if (c.x < -0.01) {
		float at = -c.x - 0.02;
		vec3 d = vec3(-cos(at), 0.0, sin(at)), side = vec3(d.z, 0.0, -d.x);
		float w = 0.022 + 0.075 * UV.y;
		p = d * (out_ + cos(a) * w * 0.5) + vec3(0.0, y + cos(a) * w * 0.8, 0.0) + side * sin(a) * w;
		v_n = normalize(side * sin(a) + vec3(0.0, cos(a), 0.0)); v_kind = 1.0;
	} else {
		float wave = 1.0 + 0.07 * sin(a * 3.0 + v_seed * 9.0 + TIME * 1.7) * UV.y, R = max(c.x, 0.018) + out_ * wave;
		v_kind = c.x > 0.05 ? 0.0 : 2.0;
		if (v_kind > 1.0) R = 0.016 + c.z * wave * UV.y * UV.y * (0.35 + 0.65 * UV.y);       // a thin stream up, a tuft of drops down
		p = vec3(cos(a) * R, y, sin(a) * R); v_n = vec3(cos(a), 0.25, sin(a));
	}
	v_way = vec3(UV.x, UV.y, sqrt(up * 2.0 + down) * T);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(mid + p, 1.0)).xyz;
}
void fragment() {
	if (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	float t = TIME, fine = texture(noise, vec2(v_way.x * 3.0 + v_seed, v_way.y * 0.55 * v_way.z * 0.4 - t * 0.9)).r, broad = texture(noise, vec2(v_way.x * 1.0 + v_seed * 3.0, v_way.y * 0.3 - t * 0.5)).r;
	float torn = smoothstep(0.0, 0.9, v_way.y);      // whole where it leaves, drops where it lands
	float a = v_kind > 1.5 ? mix(0.9, smoothstep(0.47, 0.60, fine * 0.75 + broad * 0.25), smoothstep(0.05, 0.45, v_way.y)) * 0.62
		: v_kind > 0.5 ? mix(0.8, smoothstep(0.42, 0.6, fine), torn) * 0.7
		: smoothstep(0.44, 0.64, fine * 0.65 + broad * 0.35 + 0.05 - 0.05 * torn) * 0.5 + 0.06;
	vec3 n = normalize(v_n), sky = hemisphere(vec3(0.0, 1.0, 0.0)) * 0.5 + hemisphere(n) * 0.5;
	vec3 c = mix(vec3(0.42, 0.52, 0.56), vec3(0.88, 0.94, 0.97), smoothstep(0.4, 0.7, fine)) * sky * 1.25;
	c += vec3(0.95, 0.72, 0.42) * lx_night * 0.20 * (1.0 - 0.55 * v_way.y);       // lamps below the water
	if (lx_semantic > 0.5) discard;
	ALBEDO = to_output(c);
	ALPHA = a * smoothstep(0.0, 0.25, force) * (1.0 - smoothstep(0.93, 1.0, v_way.y) * 0.7);
}
