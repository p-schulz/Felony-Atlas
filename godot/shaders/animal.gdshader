// Dogs, foxes and pigeons (scripts/game/animals.gd). COLOR.rgb: the shade times the
// colour of the instance; UV.x: a leg (its phase, 0 none) or a wing (2), UV.y: height of the hip.
// INSTANCE_CUSTOM: gait, how far the legs swing, wings (0 folded), head down.
shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "animal.gdshaderinc"
void vertex() { walk(VERTEX, UV, INSTANCE_CUSTOM); }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(vec3(0.05, 0.02, 0.3)); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 albedo = COLOR.rgb;
		ALBEDO = to_output(albedo); ROUGHNESS = 0.9;
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = to_output(albedo * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART);
	}
}
