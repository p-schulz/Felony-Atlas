// Paper on a wall (scripts/world/posters.gd): creases, a torn corner, damp from below.
shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform sampler2D sheet : filter_linear, repeat_disable;       // as painted, not decoded
varying vec3 v_pos;
vec3 decode(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cut_away(v_pos, FRAGCOORD.xy, 4.6) || peek_away(v_pos, FRAGCOORD.xy, 0.1) || lx_semantic > 0.5) discard;
	vec4 m = texture(wx_macro, v_pos.xz * 0.9 + v_pos.y * 0.7);
	vec2 e = min(UV, 1.0 - UV);
	if (e.x + e.y < 0.10 * m.r || min(e.x, e.y) < 0.02 * m.g) discard;
	vec3 sum = vec3(0.0);
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) sum += decode(textureLod(sheet, UV + dx * (float(i) - 1.0) * 0.33 + dy * (float(j) - 1.0) * 0.33, 0.0).rgb);
	vec3 albedo = sum / 9.0 * (0.72 + 0.4 * m.b) * (1.0 - 0.35 * smoothstep(0.7, 1.0, UV.y) * m.g);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz), l = light_in(n, v_pos);
	ALBEDO = to_output(albedo); ROUGHNESS = 0.9; SPECULAR = 0.1;
	SKY_LIGHT(l); EMISSION = to_output(albedo * l * SKY_PART);
}
