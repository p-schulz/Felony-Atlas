// Boxes with the painted atlas: rail cars, load beds, tanks, two-wheelers (port of the patch in web/src/traffic/skins.js).
// UV runs over a face, UV2.x says which one (0 sides, 1 front, 2 back, 3 top, 4 underside).
// Per instance: CUSTOM the atlas cell of each face (index + 128 * columns spanned, -1 none),
// 8192: the body of a fire engine, page 3 of the sheet of the country (tools/build-liveries.py),
// COLOR.rgb the paint, COLOR.a the wear (twentieths of dirt . rust; 25: inside, dry; 40 and up: burnt out).
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "scaled.gdshaderinc"
#include "lacquer.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray livery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.5;
uniform float metal = 0.12;
const vec2 GRID = vec2(8.0, 16.0);
const vec2 PAD = vec2(3.0 / 2048.0);

varying flat vec4 v_rect;
varying flat vec3 v_wear;      // dirt, rust, painted
varying flat float v_duty;
varying vec4 v_pos;

void vertex() {
	int f = int(UV2.x + 0.5);
	float cell = f == 0 ? INSTANCE_CUSTOM.x : f == 1 ? INSTANCE_CUSTOM.y : f == 2 ? INSTANCE_CUSTOM.z : f == 3 ? INSTANCE_CUSTOM.w : -1.0;
	int c = int(max(cell, 0.0) + 0.5), idx = c % 128, span = max(c / 128, 1);
	vec2 lo = vec2(float(idx % 8), float(idx / 8));
	v_rect = vec4(lo / GRID + PAD, (lo + vec2(float(span), 1.0)) / GRID - PAD);
	round_box(VERTEX, NORMAL, MODEL_MATRIX);
	UV = vec2(f == 0 || f == 3 ? VERTEX.x : VERTEX.z, f == 3 ? VERTEX.z : VERTEX.y) + 0.5;
	v_duty = cell > 8000.0 ? 1.0 : 0.0;
	if (v_duty > 0.5) {
		// The word on the left side is to be read there as well.
		if (f == 0 && VERTEX.z < 0.0) UV.x = 1.0 - UV.x;
		v_rect = f == 0 ? vec4(0.0, 0.0, 1.0, 0.5) : f == 3 ? vec4(0.0, 0.5, 1.0, 0.75) : f == 1 ? vec4(0.0, 0.75, 0.5, 1.0) : vec4(0.5, 0.75, 1.0, 1.0);
		v_rect += vec4(0.002, 0.002, -0.002, -0.002);
	}
	UV = vec2(mix(v_rect.x, v_rect.z, UV.x), mix(v_rect.w, v_rect.y, UV.y));
	v_wear = vec3(floor(COLOR.a) / 20.0, fract(COLOR.a), cell > -0.5 ? 1.0 : 0.0);
	v_pos = vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 albedo = tint * COLOR.rgb;
		vec2 uv = clamp(UV, v_rect.xy, v_rect.zw);
		vec3 det = to_linear(texture(skin, uv).rgb), msk = texture(mask, uv).rgb;
		float dirt = 0.0, rust = 0.0, r = rough, m = metal;
		if (v_duty > 0.5) {
			albedo = to_linear(texture(livery, vec3(uv, 3.0)).rgb);
			albedo *= mix(vec3(1.0), vec3(0.6, 0.53, 0.43), 0.5 * min(v_wear.x, 1.0) * smoothstep(1.0, 0.0, (uv.y - v_rect.y) / (v_rect.w - v_rect.y) < 0.5 ? 1.0 : 0.3));
			if (v_wear.x > 1.5) albedo = albedo * 0.22 + vec3(0.02);
			msk.r = 1.0;
		} else if (v_wear.z > 0.5) {
			albedo = worn_paint(det, msk, albedo, v_wear.xy, dirt, rust);
		}
		r = mix(r, 0.95, max(dirt * 0.8, rust));
		m *= 1.0 - max(dirt * 0.7, rust);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		bool inside = v_wear.x > 1.2 && v_wear.x < 1.4;          // behind an open door it is dry
		vec2 pw = inside ? vec2(0.0) : wx_surface(albedo, r, m, n, v_pos.xyz, v_pos.w, 0.5, 0.0, 0.0, 0.9, -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = m;
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float clean = v_wear.x > 1.5 ? 0.0 : 1.0 - max(dirt, rust), dark = 1.0 - smoothstep(0.02, 0.12, max(det.r, max(det.g, det.b)));
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)); EMISSION = to_output(albedo * (1.0 - m) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART + wx_reflect(pw, n, view, v_pos.xyz) + sky_in(clean * (v_wear.z > 0.5 ? mix(dark, 1.0, msk.r) : 0.15), n, view));
	}
}
