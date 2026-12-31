// Wires of the overhead line: bands that face the camera, never thinner than a pixel; what is
// thinner in truth gets paler instead. NORMAL: along the wire, UV: side, radius in m.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "light.gdshaderinc"
uniform vec3 class_colour = vec3(0.2);
varying float v_part;
varying float v_side;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, t = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	float px = max(-p.z, 0.1) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), r = max(UV.y, 0.85 * px);
	vec3 s = cross(t, p);
	VERTEX = (inverse(MODELVIEW_MATRIX) * vec4(p + (length(s) > 1e-5 ? normalize(s) : vec3(1.0, 0.0, 0.0)) * UV.x * r, 1.0)).xyz;
	v_part = UV.y / r; v_side = UV.x;
}
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1))) discard;
	if (lx_semantic > 0.5) { ALBEDO = to_output(class_colour); ALPHA = 1.0; }
	else {
		ALBEDO = to_output(vec3(0.050, 0.044, 0.040) * hemisphere(vec3(0.0, 1.0, 0.0)) * 2.0);
		ALPHA = clamp(0.30 + 1.1 * v_part, 0.0, 0.95) * (1.0 - smoothstep(0.6, 1.0, abs(v_side)) * (1.0 - v_part));
	}
}
