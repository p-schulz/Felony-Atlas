// The shine round Christmas lights: discs that face the camera. INSTANCE_CUSTOM: colour, dice. Far off
// they do not get smaller than a pixel or two, or the strings would flicker away.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform float strength = 1.0;
global uniform float wx_time;
varying flat vec3 v_rgb;
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz), far = distance(CAMERA_POSITION_WORLD, p), dice = INSTANCE_CUSTOM.a;
	float s = max(size, far * 2.2 / VIEWPORT_SIZE.y);
	v_rgb = INSTANCE_CUSTOM.rgb * (0.7 + 0.3 * sin(wx_time * (1.4 + 2.2 * fract(dice * 13.7)) + dice * 60.0)) * min(1.0, size * size / (s * s) * 1.6);
	vec3 w = p + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s;
	w += normalize(CAMERA_POSITION_WORLD - p) * 0.25;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	if (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1)) discard;
	ALBEDO = to_output(v_rgb);
	ALPHA = clamp(texture(map, UV).a * strength, 0.0, 1.0);
}
