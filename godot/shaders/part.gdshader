// Plain instanced parts: wheels, glass, hands, signal poles. The instance colour tints.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
uniform bool boxed = false;        // the mesh is TrafficView.round_box
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float strands = 0.0;       // hair; from tools/build-people.py, with corners in the shade in UV2.x
varying vec3 v_own;
varying float v_shade;

void vertex() {
	v_own = VERTEX; v_shade = strands != 0.0 ? UV2.x : 1.0;
	if (boxed) round_box(VERTEX, NORMAL, MODEL_MATRIX);
	else NORMAL = unstretched(NORMAL, MODEL_MATRIX);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 albedo = tint * COLOR.rgb * mix(1.0, v_shade, 0.6);
		if (strands > 0.0) {
			// Locks that fall from the parting, lighter where they bend.
			float a = atan(v_own.z, v_own.x + 0.012) * 14.0, k = sin(a * 5.0 + 9.0 * v_own.y * 12.0 + 2.0 * sin(a)) * 0.5 + 0.5, f = fract(sin(floor(a * 9.0 + v_own.y * 20.0) * 12.9) * 4375.5);
			albedo *= 0.62 + 0.34 * k + 0.34 * f + 0.45 * smoothstep(0.045, 0.0, abs(v_own.y - 0.075));
		}
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = albedo * (1.0 - metal) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART;
	}
}
