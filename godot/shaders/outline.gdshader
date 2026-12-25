// Lines around vehicles, people, animals and all that is made of parts. See outline.gdshaderinc.
shader_type spatial;
#include "outline.gdshaderinc"
uniform int shape = 0;             // 0 as it is, 1 TrafficView.round_box, 2 animals, which move their legs here, 3 people
#include "animal.gdshaderinc"
#include "person.gdshaderinc"
void vertex() {
	if (shape == 3) { float arm; embody(VERTEX, NORMAL, CUSTOM0, UV, int(INSTANCE_CUSTOM.x + 0.5), arm); }
	else if (shape == 1) round_box(VERTEX, NORMAL, MODEL_MATRIX);
	else { NORMAL = unstretched(NORMAL, MODEL_MATRIX); if (shape == 2) walk(VERTEX, UV, INSTANCE_CUSTOM); }
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = grown(v_at, mat3(MODEL_MATRIX) * NORMAL, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (IN_SHADOW_PASS || lx_semantic > 0.5) VERTEX = vec3(0.0);
}
void fragment() { if (cut_away(v_at, FRAGCOORD.xy, 4.6)) discard; ALBEDO = INK; }
