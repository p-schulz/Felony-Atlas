// The flat flare a siren draws across the lens. The quad faces the eye: x its length, z its height.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
varying vec2 v_at;
void vertex() {
	vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	v_at = VERTEX.xz * 2.0;
	c.xyz += vec3(VERTEX.x * length(MODEL_MATRIX[0].xyz), VERTEX.z * length(MODEL_MATRIX[2].xyz), 0.0) - normalize(c.xyz) * 1.2;
	POSITION = PROJECTION_MATRIX * c;
}
void fragment() {
	if (cut_away(NODE_POSITION_WORLD, FRAGCOORD.xy, 4.6)) discard;
	float x = abs(v_at.x), y = abs(v_at.y);
	float line = exp(-x * 4.5) * exp(-y * y * 26.0) * (1.0 - x), core = exp(-(x * x * 420.0 + y * y * 3.0));
	ALBEDO = to_output(COLOR.rgb * 2.4 + vec3(core));
	ALPHA = clamp(line * 0.85 + core, 0.0, 1.0);
}
