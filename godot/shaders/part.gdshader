// Plain instanced parts: wheels, glass, hands, signal poles. The instance colour tints.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
#include "skull.gdshaderinc"
#include "paint.gdshaderinc"
uniform bool worn = false;         // on a head: INSTANCE_CUSTOM is its shape
uniform bool boxed = false;        // the mesh is TrafficView.round_box
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float strands = 0.0;       // hair; from tools/build-people.py, with corners in the shade in UV2.x
varying vec3 v_own;
varying vec3 v_out;
varying float v_shade;
varying float v_groove;            // between two strands

void vertex() {
	v_own = VERTEX; v_out = NORMAL; v_shade = strands != 0.0 ? UV2.x : 1.0; v_groove = strands > 0.0 ? UV2.y : 0.0;
	if (worn) skull(VERTEX, INSTANCE_CUSTOM, VERTEX, NORMAL);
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
			// The strands are in the mesh; here they get dark roots, single hairs and a sheen that runs round the head.
			float w = atan(v_own.z, v_own.x + 0.045), hairs = sin(w * 190.0 + 7.0 * sin(w * 23.0) + 60.0 * v_own.y) * (1.0 - smoothstep(0.004, 0.02, fwidth(w)));
			float up = normalize(v_out).y, sheen = exp(-pow((up - 0.62 - 0.10 * sin(w * 31.0)) / 0.17, 2.0));
			albedo *= (1.0 + 0.16 * hairs) * mix(1.05, 0.30, v_groove);
			albedo += (albedo * 1.1 * (1.0 - smoothstep(0.05, 0.5, albedo.g)) + 0.012) * sheen * (1.0 - 0.8 * v_groove);
		}
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = to_output(albedo * (1.0 - metal) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART);
		if (worn && wx_paint.w > 0.0) EMISSION += to_output(pt_figure(albedo, n, dot(NORMAL, VIEW)));
	}
}
