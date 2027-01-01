// Helicopters (scripts/game/heli_model.gd). COLOR.rgb: the colour, COLOR.a: how much of it is the
// paint; UV.x roughness, UV.y glass or not, UV2.x lamp: 1 red beacon, 2 white, 3 a lit window.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "lacquer.gdshaderinc"
#include "paint.gdshaderinc"
uniform vec3 paint = vec3(0.5);
uniform float burnt = 0.0;
uniform float powered = 0.0;
uniform float gone = 0.0;          // of the cloth of an airship: burnt away
uniform float near = 0.0;          // m from the camera inside which it is not drawn: nobody looks out of an airship by mistake
varying vec3 v_own;
void vertex() { v_own = VERTEX; NORMAL = normalize(NORMAL); }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (!IN_SHADOW_PASS && near > 0.0 && length(VERTEX) < near * (0.8 + 0.4 * fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453))) discard;
	float ember = 0.0;
	if (gone > 0.0) {
		// From the middle of its back to both ends.
		float hole = gone * 1.5 - 0.35 * texture(wx_noise, v_own.xz * 0.05 + v_own.y * 0.03).r - 0.4 * abs(v_own.x) / 17.0 - 0.25 * (1.0 - v_own.y / 11.0);
		if (hole > 0.0) discard;
		ember = smoothstep(-0.07, 0.0, hole);
	}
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
			if (UV2.x > 1.5 && UV2.x < 2.5) e = vec3(3.0, 2.9, 2.5);
			else if (UV2.x > 2.5) e = vec3(1.0, 0.62, 0.30) * 1.3;
			else if (UV2.x > 0.5) e = vec3(4.0, 0.1, 0.05) * smoothstep(0.75, 0.95, sin(TIME * 6.0));
		}
		if (wx_paint.w > 0.0) e += pt_figure(albedo, n, abs(dot(n, view))) * 0.5 * (1.0 - burnt);
		EMISSION = to_output(e + vec3(2.6, 0.42, 0.04) * ember * ember);
	}
}
