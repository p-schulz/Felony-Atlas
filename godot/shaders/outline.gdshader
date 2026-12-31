// Lines around vehicles, people, animals and all that is made of parts. See outline.gdshaderinc.
shader_type spatial;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "outline.gdshaderinc"
uniform int shape = 0;             // 0 as it is, 1 TrafficView.round_box, 2 animals, which move their legs here, 3 people, 4 vehicle bodies, 5 what is worn on a head
#include "animal.gdshaderinc"
#include "person.gdshaderinc"
#include "doors.gdshaderinc"
varying flat ivec2 v_door;         // code, layer
varying vec3 v_own;
void vertex() {
	v_own = VERTEX; v_door = ivec2(0);
	if (shape == 4) {
		vec4 c = INSTANCE_CUSTOM; int zones, glass; float amount;
		v_door.x = unpack_damage(c, zones, glass); v_door.y = int(c.x + 0.5) % 16;
		VERTEX = crumple(VERTEX, v_door.y, zones, fract(dot(COLOR.rgb, vec3(3.1, 5.7, 9.3))), amount);
	}
	if (shape == 3) { float arm; embody(VERTEX, NORMAL, CUSTOM0, UV, int(INSTANCE_CUSTOM.x + 0.5), arm); }
	else if (shape == 1) round_box(VERTEX, NORMAL, MODEL_MATRIX);
	else { if (shape == 5) skull(VERTEX, INSTANCE_CUSTOM, VERTEX, NORMAL); NORMAL = unstretched(NORMAL, MODEL_MATRIX); if (shape == 2) walk(VERTEX, UV, INSTANCE_CUSTOM); }
	v_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = grown(v_at, mat3(MODEL_MATRIX) * NORMAL, VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE);
	if (IN_SHADOW_PASS || lx_semantic > 0.5) VERTEX = vec3(0.0);
}
void fragment() { if (v_door.x > 0 && not_here(v_own, v_door.y, v_door.x)) discard; if (cut_away(v_at, FRAGCOORD.xy, 4.6)) discard; ALBEDO = INK; }
