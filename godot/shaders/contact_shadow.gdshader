// Soft shadow on the ground under a vehicle.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "cut.gdshaderinc"
uniform sampler2D map : filter_linear_mipmap, repeat_disable;
uniform float strength = 0.7;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + normalize(CAMERA_POSITION_WORLD - w) * 0.05, 1.0);
}
void fragment() { if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard; ALBEDO = vec3(0.0); ALPHA = texture(map, UV).a * strength * COLOR.a; }
