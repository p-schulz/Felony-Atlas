// Faces of motorway signs (scripts/world/road_boards.gd). CUSTOM.x: place on the painted sheet, -1: too
// far away for letters. COLOR: the board, a: 0 white letters, 1 black ones.
shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
uniform sampler2D sheet : filter_linear, repeat_disable;       // as painted, not decoded
uniform vec3 class_colour = vec3(0.2);
const vec2 GRID = vec2(4.0, 8.0);
varying flat vec4 v_inst;
vec3 decode(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
void vertex() { v_inst = INSTANCE_CUSTOM; NORMAL = unstretched(NORMAL, MODEL_MATRIX); }
void fragment() {
	vec3 at_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!IN_SHADOW_PASS && cut_away(at_w, FRAGCOORD.xy, 4.6)) discard;
	if (!FRONT_FACING) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(class_colour); }
	else {
		vec2 q = UV, dx = dFdx(UV), dy = dFdy(UV);
		vec3 albedo = COLOR.rgb, ink = mix(vec3(0.8), vec3(0.01), COLOR.a);
		if (v_inst.x >= -0.5) {
			float slot = floor(v_inst.x + 0.5);
			vec2 at = vec2(mod(slot, GRID.x), floor(slot / GRID.x));
			vec3 sum = vec3(0.0);
			for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) {
				vec2 o = q + dx * (float(i) - 1.5) * 0.25 + dy * (float(j) - 1.5) * 0.25;
				sum += decode(textureLod(sheet, (at + clamp(o, vec2(0.004), vec2(0.996))) / GRID, 0.0).rgb);
			}
			albedo = sum / 16.0;
		} else {
			// Rows of something, from afar.
			float row = fract(q.y * 4.0), on = step(0.3, row) * step(row, 0.72) * step(0.1, q.x) * step(q.x, 0.5 + 0.35 * fract(sin(floor(q.y * 4.0) * 7.7 + v_inst.y) * 43.7)) * step(0.06, q.y) * step(q.y, 0.94);
			albedo = mix(albedo, ink, on * 0.55);
		}
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), l = light_in(n, at_w);
		ALBEDO = to_output(albedo);
		ROUGHNESS = 0.45; SPECULAR = 0.3;
		// Their film throws the light of the headlights back.
		SKY_LIGHT(l); EMISSION = to_output(albedo * l * SKY_PART + albedo * mix(0.3, 0.5, lx_night));
	}
}
