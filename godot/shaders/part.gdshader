// Plain instanced parts: wheels, glass, hands, signal poles. The instance colour tints.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
uniform bool boxed = false;        // the mesh is TrafficView.round_box
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;

void vertex() {
	if (boxed) round_box(VERTEX, NORMAL, MODEL_MATRIX);
	else NORMAL = unstretched(NORMAL, MODEL_MATRIX);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 albedo = tint * COLOR.rgb;
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = albedo * (1.0 - metal) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART;
	}
}
