// Christmas decorations (scripts/world/festive.gd). COLOR.rgb: linear; COLOR.a: how much it swings in the
// wind. UV.x: how brightly it shines at night (0: matte), UV.y: when it twinkles. INSTANCE_CUSTOM.x: a dice.
shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
varying vec3 v_n;
varying vec3 v_pos;
varying flat vec3 v_paint;

void vertex() {
	float dice = INSTANCE_CUSTOM.x;
	float k = floor(fract(dice) * 4.99);
	v_paint = UV.x > -0.5 ? COLOR.rgb : k < 1.0 ? vec3(0.55, 0.012, 0.02) : k < 2.0 ? vec3(0.78, 0.45, 0.08) : k < 3.0 ? vec3(0.02, 0.1, 0.42) : k < 4.0 ? vec3(0.03, 0.26, 0.06) : vec3(0.6, 0.62, 0.66);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = wx_time * 1.7 + v_pos.x * 0.31 + v_pos.z * 0.23;
	vec3 blow = vec3(sin(t), 0.0, cos(t * 0.8 + 1.3)) * 0.07 * COLOR.a;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_pos += blow;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_pos, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(v_pos, 1.0)).xyz;
	UV2.x = max(0.0, UV.x) * (0.72 + 0.28 * sin(wx_time * (1.6 + 2.0 * fract(UV.y * 7.3)) + (UV.y + dice) * 40.0));
}
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1))) discard;
	if (lx_semantic > 0.5) discard;
	vec3 n = normalize(v_n) * (FRONT_FACING ? 1.0 : -1.0), albedo = v_paint;
	float shine = UV2.x;
	// Snow lies on what is matte.
	float snow = smoothstep(0.45, 0.8, n.y + 0.5 * (texture(wx_noise, v_pos.xz * 1.7 + v_pos.y * 0.9).r - 0.5)) * wx_snow * step(UV.x, 0.01);
	albedo = mix(albedo, vec3(0.78, 0.82, 0.88), snow * 0.85);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = to_output(albedo); ROUGHNESS = mix(UV.x < -0.5 ? 0.18 : 0.6, 0.9, snow); SPECULAR = 0.6;
	vec3 l = light_in(n, v_pos);
	SKY_LIGHT(l);
	EMISSION = to_output(albedo * l * SKY_PART + COLOR.rgb * shine * mix(0.55, 2.4, lx_night));
}
