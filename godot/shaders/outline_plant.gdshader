// Ink lines around trees: the crown once more, black, a little larger and further away, so that it
// shows at the rim and where one branch is well in front of another. None around bare trees.
shader_type spatial;
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled, ambient_light_disabled;
#include "cut.gdshaderinc"
#include "plant.gdshaderinc"
global uniform float lx_semantic;
global uniform float lx_ink;       // THICKNESS in the options
global uniform float wx_rain;
global uniform float wx_time;
uniform float width = 3.0;         // px on a picture 720 px high
uniform float behind = 1.1;        // m
const vec3 INK = vec3(0.004, 0.004, 0.008);
varying flat vec3 v_tree;          // kind, how burnt, number of the twig
varying flat float v_wood;
varying vec3 v_at;                 // the point as it is on the tree, for the camera
varying vec3 v_world;
void vertex() {
	float k = INSTANCE_CUSTOM.y * 16.0;
	v_tree = vec3(floor(k + 0.5), clamp(INSTANCE_CUSTOM.z, 0.0, 1.0), COLOR.r); v_wood = step(0.9, COLOR.b);
	bool needles = v_tree.x == 6.0 || v_tree.x == 7.0;
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p += swayed(p, COLOR, UV, INSTANCE_CUSTOM.x, wx_rain, wx_time);
	vec3 e = (VIEW_MATRIX * vec4(p, 1.0)).xyz, n = mat3(VIEW_MATRIX) * normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_at = e; v_world = p;
	float far = length(e), px = 2.0 / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1])) * (abs(PROJECTION_MATRIX[2][3]) > 0.5 ? max(-e.z, 0.1) : 1.0);
	// It gets thin with the distance and with the leaves.
	float wide = width * lx_ink * (1.0 - smoothstep(70.0, 125.0, far)) * (needles ? 1.0 : 1.0 - smoothstep(0.35, 0.7, season.w));
	e.xy += n.xy / max(length(n.xy), 0.35) * min(wide * max(VIEWPORT_SIZE.y / 720.0, 0.8) * px, 0.16);
	VERTEX = e * (1.0 + (v_wood > 0.5 ? 0.4 : behind) / max(far, 0.1));
	if (wide < 0.05 || v_tree.y > 0.5 || IN_SHADOW_PASS || lx_semantic > 0.5) VERTEX = vec3(0.0);
}
void fragment() {
	if (cut_away(v_world, FRAGCOORD.xy, 4.6)) discard;
	if (v_wood < 0.5) {
		vec4 t = texture(leaves, UV);
		if (t.a < 0.42) discard;
		bool needles = v_tree.x == 6.0 || v_tree.x == 7.0;
		if (!needles && t.b < 0.5 && fract(t.g * 7.0 + v_tree.z * 3.7) < season.w * 1.05) discard;      // fallen
		if (fract(t.g * 5.0 + v_tree.z * 2.3) < v_tree.y * 0.75) discard;
	}
	if (you.w > 0.0 && opened(v_at, (VIEW_MATRIX * vec4(you.xyz, 1.0)).xyz, FRAGCOORD.xy)) discard;
	ALBEDO = INK;
}
