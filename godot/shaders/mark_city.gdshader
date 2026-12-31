// Marks the furniture of the streets for ink_things.gdshader: benches, lamps, signs, parked cars and whatever else a
// vehicle can take along share their meshes with the city, so they are drawn once more, without a colour. Works like outline_city.gdshader.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
stencil_mode write, compare_always, 1;
#include "cut.gdshaderinc"
global uniform float lx_semantic;
uniform int which = 0;             // a bit per class (Materials.groups), from class 16 on
varying vec3 v_at;
void vertex() {
	int g = int(CUSTOM0.g * 255.0 + 0.5) - 16;
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(v_at, 1.0)).xyz * 0.9992;      // a hair nearer than itself
	if (g < 0 || (which >> g & 1) == 0 || int(CUSTOM0.b * 255.0 + 0.5) >= 64 || lx_semantic > 0.5) VERTEX = vec3(0.0);
}
void fragment() { if (cut_away(v_at, FRAGCOORD.xy, 4.6) || peek_away(v_at, FRAGCOORD.xy, 0.1)) discard; ALBEDO = vec3(0.0); ALPHA = 0.0; }
