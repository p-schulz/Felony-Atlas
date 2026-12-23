// Blood stains and tyre prints: lit decals, alpha and drying colour per instance.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, depth_draw_never, blend_mix;
#include "light.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
void vertex() { VERTEX += normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * 0.02; }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	vec4 t = texture(map, UV);
	vec3 albedo = to_linear(t.rgb) * COLOR.rgb;
	ALBEDO = to_output(albedo);
	ROUGHNESS = 0.7;
	EMISSION = to_output(albedo * hemisphere(vec3(0.0, 1.0, 0.0)));
	ALPHA = t.a * COLOR.a;
}
