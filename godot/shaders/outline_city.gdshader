// Lines around the furniture of the streets, which shares its meshes with houses and roads: only
// the classes in `which` get them. See outline.gdshaderinc.
shader_type spatial;
#include "outline.gdshaderinc"
uniform int which = 0;             // a bit per class (Materials.groups), from class 16 on
void vertex() {
	int g = int(CUSTOM0.g * 255.0 + 0.5) - 16;
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = grown(v_at, mat3(MODEL_MATRIX) * NORMAL, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	// Loose pieces leave a hole in their tile (surface.gdshaderinc).
	if (g < 0 || (which >> g & 1) == 0 || int(CUSTOM0.b * 255.0 + 0.5) >= 64 || IN_SHADOW_PASS || lx_semantic > 0.5) VERTEX = vec3(0.0);
}
void fragment() { if (cut_away(v_at, FRAGCOORD.xy, 4.6) || peek_away(v_at, FRAGCOORD.xy, 0.1) || bay_away(v_at, 0.9)) discard; ALBEDO = INK; }
