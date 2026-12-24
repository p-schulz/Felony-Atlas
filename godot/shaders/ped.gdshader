// People: a row of the part's texture per style (INSTANCE_CUSTOM.x); its alpha says where the
// clothing or skin colour of the instance applies.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "scaled.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform float rough = 0.9;
uniform float cloth = 0.0;         // patterns: 0 none, 1 shirts, 2 trousers
varying flat float v_plain;        // a uniform: no patterns (CUSTOM.w)
varying flat float v_soot;         // burnt (CUSTOM.z)
varying vec3 v_cloth;              // place on the part, what the colour says
void vertex() {
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
	v_plain = INSTANCE_CUSTOM.w; v_soot = INSTANCE_CUSTOM.z;
	v_cloth = vec3(UV, fract(sin(dot(vec4(COLOR.rgb, INSTANCE_CUSTOM.x), vec4(12.99, 78.23, 37.72, 3.17))) * 43758.55)); UV.y = (UV.y + INSTANCE_CUSTOM.x) / 8.0;
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec4 t = texture(map, UV);
		t.rgb = to_linear(t.rgb);
		vec3 dye = COLOR.rgb;
		float gloss = rough;
		if (cloth > 0.5 && v_plain < 0.5 && max(dye.r, max(dye.g, dye.b)) > 0.05) {        // uniforms and black stay plain
			float h = v_cloth.z; vec2 p = v_cloth.xy;
			vec3 other = h * 7.0 - floor(h * 7.0) < 0.5 ? dye * 0.35 : mix(dye, vec3(0.75), 0.6);
			if (cloth < 1.5) {
				if (h < 0.16) { vec2 q = step(vec2(0.5), fract(p * vec2(16.0, 9.0))); dye = mix(dye, other, 0.4 * (q.x + q.y)); }        // checked
				else if (h < 0.28) dye = mix(dye, other, step(0.6, fract(p.y * 8.0)));                                                   // hoops
				else if (h < 0.36) dye = mix(dye, other, step(0.8, fract(p.x * 24.0)));                                                  // pinstripes
				else if (h < 0.46) dye = mix(dye, other, step(0.62, p.y) * 0.9);                                                         // two halves
				else if (h < 0.52) { vec2 q = p * vec2(9.0, 6.0); dye = mix(dye, other, step(0.55, fract(sin(dot(floor(q), vec2(12.9, 78.2))) * 4375.5))); }   // camouflage
				else if (h < 0.60) { vec2 q = abs(fract(p * vec2(10.0, 6.0)) - 0.5); dye = mix(dye * (1.0 - 0.35 * step(0.36, q.x)), other, 0.75 * max(step(0.45, q.x), step(0.45, q.y))); }      // tartan
				else if (h < 0.68) { float k = fract(p.y * 34.0 + 0.25 * sin(p.x * 180.0)); dye *= 0.72 + 0.4 * smoothstep(0.1, 0.6, k) * smoothstep(1.0, 0.7, k); }                             // coarse wool
				else if (h < 0.74) { dye = mix(vec3(0.05, 0.033, 0.022), dye, 0.25); gloss = 0.42; dye *= 0.8 + 0.5 * step(0.94, fract(p.x * 6.0)); }                                             // leather
				else if (h < 0.78) { dye = vec3(0.75, 0.62, 0.04); float b = step(0.4, fract(p.y * 3.0)) * step(fract(p.y * 3.0), 0.58); dye = mix(dye, vec3(0.8), b); gloss = mix(gloss, 0.35, b); }     // for road works
			} else if (h < 0.35) dye *= 0.8 + 0.5 * exp(-pow((fract(p.x * 2.0) - 0.5) * 5.0, 2.0)) * smoothstep(0.9, 0.5, p.y);          // washed denim
			else if (h < 0.45) dye = mix(dye, other, step(0.9, fract(p.x * 2.0 + 0.2)));                                                 // side stripe
			dye *= 0.93 + 0.14 * fract(sin(dot(floor(p * vec2(96.0, 64.0)), vec2(12.9, 78.2))) * 4375.5);
		}
		vec3 albedo = mix(t.rgb, t.rgb * dye, t.a);
		if (v_soot > 0.0) {
			float ash = fract(sin(dot(floor(v_cloth.xy * vec2(40.0, 26.0)), vec2(12.9, 78.2))) * 4375.5);
			albedo = mix(albedo, vec3(0.009, 0.008, 0.0075) * (0.6 + 1.6 * ash * ash), clamp(v_soot * 1.5 - 0.5 * ash, 0.0, 1.0));
		}
		ALBEDO = to_output(albedo);
		ROUGHNESS = gloss;
		vec3 sky = light_in(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		SKY_LIGHT(sky); EMISSION = to_output(albedo * sky * SKY_PART);
	}
}
