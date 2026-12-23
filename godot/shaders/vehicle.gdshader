// Vehicle bodies with the painted atlas (port of the patch in web/src/traffic/skins.js).
// UV runs over a face, UV2.x says which one (0 sides, 1 front, 2 back, 3 top, 4 underside).
// Per instance: CUSTOM the atlas cell of each face (index + 128 * columns spanned, -1 none),
// COLOR.rgb the paint, COLOR.a the wear (twentieths of dirt . rust; 40 and up: burnt out).
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.5;
uniform float metal = 0.12;
const vec2 GRID = vec2(8.0, 16.0);
const vec2 PAD = vec2(3.0 / 2048.0);

varying flat vec4 v_rect;
varying flat vec3 v_wear;      // dirt, rust, painted
varying flat vec4 v_trim;      // extra paint: 0 none, 1 stripes, 2 lower half, 3 roof and lower edge; its colour
varying vec3 v_face;           // place on the face, which face
varying vec4 v_pos;

float hash1(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

void vertex() {
	int f = int(UV2.x + 0.5);
	float cell = f == 0 ? INSTANCE_CUSTOM.x : f == 1 ? INSTANCE_CUSTOM.y : f == 2 ? INSTANCE_CUSTOM.z : f == 3 ? INSTANCE_CUSTOM.w : -1.0;
	int c = int(max(cell, 0.0) + 0.5), idx = c % 128, span = max(c / 128, 1);
	vec2 lo = vec2(float(idx % 8), float(idx / 8));
	v_rect = vec4(lo / GRID + PAD, (lo + vec2(float(span), 1.0)) / GRID - PAD);
	v_face = vec3(UV, float(f));
	// Some private cars in colour have more than one paint. The plain car cells only: liveries,
	// vans and lorries keep theirs.
	float h = hash1(dot(COLOR, vec4(3.1, 5.7, 9.3, 1.7))), hi = max(COLOR.r, max(COLOR.g, COLOR.b)), lo2 = min(COLOR.r, min(COLOR.g, COLOR.b));
	v_trim = vec4(0.0);
	if (cell > 0.5 && c < 8 && c != 7 && hi - lo2 > 0.12 * hi && h < 0.3) v_trim = vec4(floor(h * 10.0) + 1.0, hash1(h * 77.0) < 0.55 ? vec3(0.8, 0.78, 0.72) : vec3(0.025, 0.026, 0.03));
	UV = vec2(mix(v_rect.x, v_rect.z, UV.x), mix(v_rect.w, v_rect.y, UV.y));
	v_wear = vec3(floor(COLOR.a) / 20.0, fract(COLOR.a), cell > -0.5 ? 1.0 : 0.0);
	v_pos = vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 albedo = tint * COLOR.rgb;
		vec2 uv = clamp(UV, v_rect.xy, v_rect.zw);
		vec3 det = to_linear(texture(skin, uv).rgb), msk = texture(mask, uv).rgb;
		float dirt = 0.0, rust = 0.0, r = rough, m = metal;
		if (v_wear.z > 0.5) {
			float trim = 0.0;
			if (v_trim.x > 2.5) trim = v_face.z < 2.5 ? 1.0 - smoothstep(0.2, 0.22, v_face.y) : 0.0;
			else if (v_trim.x > 1.5) trim = v_face.z < 2.5 ? 1.0 - smoothstep(0.44, 0.46, v_face.y) : 0.0;
			else if (v_trim.x > 0.5 && v_face.z > 0.5) { float a = abs((v_face.z > 2.5 ? v_face.y : v_face.x) - 0.5); trim = smoothstep(0.03, 0.04, a) * (1.0 - smoothstep(0.13, 0.14, a)); }
			vec3 base = mix(det, det * mix(albedo, v_trim.yzw, trim), msk.r);
			dirt = clamp(msk.g * min(v_wear.x, 1.0), 0.0, 1.0);
			rust = clamp(msk.b * v_wear.y * 1.4, 0.0, 1.0);
			base *= mix(vec3(1.0), vec3(0.6, 0.53, 0.43), dirt);
			base = mix(base, vec3(0.30, 0.15, 0.07) * (0.55 + det), rust * msk.r + rust * 0.35 * (1.0 - msk.r));
			if (v_wear.x > 1.5) base = base * 0.22 + vec3(0.02);
			albedo = base;
		}
		r = mix(r, 0.95, max(dirt * 0.8, rust));
		m *= 1.0 - max(dirt * 0.7, rust);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec2 pw = wx_surface(albedo, r, m, n, v_pos.xyz, v_pos.w, 0.5, 0.0, 0.0, 0.9, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = m;
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), ref = reflect(-view, n);
		// The sky in lacquer and glass; dirt and rust are dull.
		float clean = v_wear.x > 1.5 ? 0.0 : 1.0 - max(dirt, rust), fres = pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0), dark = 1.0 - smoothstep(0.02, 0.12, max(det.r, max(det.g, det.b)));
		float gloss = clean * (v_wear.z > 0.5 ? mix(dark, 1.0, msk.r) : 0.15) * (0.05 + 0.5 * fres) * smoothstep(-0.1, 0.35, ref.y);
		EMISSION = to_output(albedo * (1.0 - m) * hemisphere(n) + wx_reflect(pw, n, view, v_pos.xyz) + gloss * (1.0 - wx_snow) * mix(wx_sky_h, wx_sky_z, clamp(ref.y, 0.0, 1.0)));
	}
}
