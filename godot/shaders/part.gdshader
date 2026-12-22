// Plain instanced parts: wheels, glass, hands, signal poles. The instance colour tints.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled;
#include "light.gdshaderinc"
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;

void fragment() {
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 albedo = tint * COLOR.rgb;
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		METALLIC = metal;
		EMISSION = albedo * (1.0 - metal) * hemisphere(n);
	}
}
