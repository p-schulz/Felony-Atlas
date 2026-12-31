// Helicopters (scripts/game/heli_model.gd). COLOR.rgb: the colour, COLOR.a: how much of it is the
// paint; UV.x roughness, UV.y glass or not, UV2.x lamp: 1 red beacon, 2 white.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "lacquer.gdshaderinc"
uniform vec3 paint = vec3(0.5);
uniform float burnt = 0.0;
uniform float powered = 0.0;
void vertex() { NORMAL = normalize(NORMAL); }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(vec3(0.0, 0.0, 0.2705)); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 albedo = mix(COLOR.rgb, COLOR.rgb * paint, COLOR.a);
		albedo = mix(albedo, albedo * 0.15 + vec3(0.015), burnt);
		float gloss = (1.0 - burnt) * (UV.y > 0.5 ? 1.8 : 1.0 - UV.x);
		ALBEDO = to_output(albedo);
		ROUGHNESS = mix(UV.x, 0.95, burnt);
		SKY_LIGHT(hemisphere(n)); vec3 e = albedo * hemisphere(n) * SKY_PART + sky_in(gloss, n, view);
		if (powered > 0.5) {
			if (UV2.x > 1.5) e = vec3(3.0, 2.9, 2.5);
			else if (UV2.x > 0.5) e = vec3(4.0, 0.1, 0.05) * smoothstep(0.75, 0.95, sin(TIME * 6.0));
		}
		EMISSION = to_output(e);
	}
}
