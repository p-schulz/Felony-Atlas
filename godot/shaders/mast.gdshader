// Masts and arms of the overhead line (core/src/view/overhead.cpp), and cameras
// (scripts/game/cameras.gd). COLOR: linear colour.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform vec3 class_colour = vec3(0.2);
varying vec3 v_pos;
varying vec3 v_n;

void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1))) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize(v_n), albedo = COLOR.rgb * (0.7 + 0.6 * texture(wx_noise, vec2(v_pos.x + v_pos.z, v_pos.y * 0.6) * 0.8).r);
		float rough = 0.6, metal = 0.0;
		wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.4, 0.0, 0.0, 0.8, -1.0, 0.0);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART);
	}
}
