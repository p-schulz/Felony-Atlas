// Sculpted vehicles (assets/models/vehicles.glb) with their painted sheets (tools/build-models.py).
// UV: the place on the sheet, UV2.x: 0 painted, 1 the underside. Per instance: COLOR.rgb the paint,
// COLOR.a the wear as in vehicle.gdshader; CUSTOM the layer, how bright the tail lamps are (1: brakes),
// the headlamps (-1: the vehicle is turned round, its front lamps are red), indicator (-1 left, 1 right).
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "scaled.gdshaderinc"
#include "lacquer.gdshaderinc"
uniform sampler2DArray skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray mask : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat vec4 v_inst;
varying flat vec3 v_wear;
varying flat vec4 v_trim;      // extra paint: 0 none, 1 stripes, 2 lower half, 3 roof; its colour
varying vec3 v_own;            // place on the vehicle
varying vec4 v_pos;

float hash1(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

void vertex() {
	v_inst = INSTANCE_CUSTOM;
	v_wear = vec3(floor(COLOR.a) / 20.0, fract(COLOR.a), UV2.x);
	v_own = VERTEX;
	float h = hash1(dot(COLOR, vec4(3.1, 5.7, 9.3, 1.7))), hi = max(COLOR.r, max(COLOR.g, COLOR.b)), lo = min(COLOR.r, min(COLOR.g, COLOR.b));
	v_trim = vec4(0.0);
	if (v_inst.x < 4.5 && hi - lo > 0.12 * hi && h < 0.3) v_trim = vec4(floor(h * 10.0) + 1.0, hash1(h * 77.0) < 0.55 ? vec3(0.8, 0.78, 0.72) : vec3(0.025, 0.026, 0.03));
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
	v_pos = vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec3 uv = vec3(UV, floor(v_inst.x + 0.5));
		vec3 det = to_linear(texture(skin, uv).rgb);
		vec4 msk = texture(mask, uv);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 paint = COLOR.rgb;
		float trim = 0.0;
		if (v_trim.x > 2.5) trim = smoothstep(1.12, 1.14, v_own.y);
		else if (v_trim.x > 1.5) trim = 1.0 - smoothstep(0.56, 0.57, v_own.y);
		else if (v_trim.x > 0.5) { float a = abs(v_own.z); trim = smoothstep(0.05, 0.06, a) * (1.0 - smoothstep(0.24, 0.25, a)) * smoothstep(0.35, 0.6, n.y + 0.4 * abs(n.x)); }
		paint = mix(paint, v_trim.yzw, trim);
		float dirt, rust, r = 0.42, m = 0.12;
		vec3 albedo = worn_paint(det, vec3(msk.rg, msk.b * smoothstep(0.7, 1.0, msk.r)), paint, v_wear.xy, dirt, rust);
		float lamp = v_wear.x > 1.5 ? 0.0 : 1.0 - msk.a;
		float clean = v_wear.x > 1.5 ? 0.0 : 1.0 - max(dirt, rust);
		float pane = (1.0 - msk.r) * smoothstep(0.4, 0.9, msk.b);
		if (v_wear.z > 0.5) { albedo = vec3(0.012); clean = 0.0; lamp = 0.0; pane = 0.0; }
		r = mix(mix(0.75, r, msk.r), 0.08, pane);
		r = mix(r, 0.95, max(dirt * 0.8, rust));
		m *= clean;
		vec2 pw = wx_surface(albedo, r, m, n, v_pos.xyz, v_pos.w, 0.5, 0.0, 0.0, 0.9, -1.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = m; SPECULAR = mix(0.5, 0.8, pane);
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
		vec3 e = albedo * (1.0 - m) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART + wx_reflect(pw, n, view, v_pos.xyz) + sky_in(clean * mix(0.12, 1.0, max(msk.r, pane)) * (1.0 + 1.4 * pane), n, view);
		if (lamp > 0.02) {
			// White, red or orange glass: each has its own switch.
			float red = step(det.g * 4.0, det.r), orange = (1.0 - red) * step(det.b * 3.0, det.r), white = 1.0 - max(red, orange);
			float side = step(0.0, v_own.z * v_inst.w) * abs(v_inst.w);
			vec3 glow = white * (v_inst.z > 0.0 ? vec3(3.2, 3.0, 2.5) * v_inst.z : -v_inst.z * vec3(1.8, 0.05, 0.03)) + red * vec3(3.4, 0.12, 0.05) * v_inst.y + orange * vec3(3.4, 1.1, 0.06) * side;
			e = mix(e, max(e, glow * (0.25 + 0.75 * lamp)), smoothstep(0.02, 0.3, lamp));
		}
		EMISSION = to_output(e);
	}
}
