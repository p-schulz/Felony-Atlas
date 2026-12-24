// Dogs, foxes and pigeons (scripts/game/animals.gd). COLOR.rgb: the shade times the
// colour of the instance; UV.x: a leg (its phase, 0 none) or a wing (2), UV.y: height of the hip.
// INSTANCE_CUSTOM: gait, how far the legs swing, wings (0 folded), head down.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, cull_disabled;
#include "light.gdshaderinc"
void vertex() {
	float gait = INSTANCE_CUSTOM.x, swing = INSTANCE_CUSTOM.y, wings = INSTANCE_CUSTOM.z, down = INSTANCE_CUSTOM.w;
	if (UV.x > 1.5) {
		float s = sign(VERTEX.z);
		bool fly = wings > 0.01;
		float a = fly ? sin(gait * 28.0) * 0.9 : -1.3, z = (abs(VERTEX.z) - 0.04) * (fly ? 1.0 : 0.4);
		VERTEX.y += z * sin(a); VERTEX.z = s * (0.055 + z * cos(a));
	} else if (UV.x > 0.01) {
		float a = sin(gait * 6.2832 + UV.x * 6.2832) * swing, y = VERTEX.y - UV.y;
		VERTEX.x -= y * sin(a); VERTEX.y = UV.y + y * cos(a);
	} else if (UV.x < -0.5) VERTEX.y -= down * 0.8 * max(0.0, VERTEX.x);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(vec3(0.05, 0.02, 0.3)); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 albedo = COLOR.rgb;
		ALBEDO = to_output(albedo); ROUGHNESS = 0.9;
		EMISSION = to_output(albedo * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
	}
}
