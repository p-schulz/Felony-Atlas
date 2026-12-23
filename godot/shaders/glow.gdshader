// Light thrown on the ground, halos, beams: added to the picture.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform float strength = 1.0;
uniform float lift = 0.0;      // m toward the eye
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + normalize(CAMERA_POSITION_WORLD - w) * lift, 1.0);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	ALBEDO = to_output(tint * COLOR.rgb);
	ALPHA = clamp(texture(map, UV).a * strength, 0.0, 1.0);
}
