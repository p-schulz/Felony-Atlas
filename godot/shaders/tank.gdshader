// The tank: hull and turret from tools/models/tank.py. No sheet, the paint is worked out here.
// UV2.x: 0 paint, 1 steel, 2 rubber, 3 track (UV: metres along it, across), 4 glass, 5 headlamp, 6 tail lamp,
// 7 a hole, 8 canvas; UV.x of the rest: 1 on worn edges. Per instance: COLOR.rgb the paint, COLOR.a the wear as in
// vehicle.gdshader; CUSTOM: metres the tracks have run, headlamps, tail lamps.
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "scaled.gdshaderinc"
#include "lacquer.gdshaderinc"
const float LINK = 0.17;

varying flat vec3 v_inst;
varying flat vec2 v_wear;
varying flat float v_kind;
varying vec3 v_own;
varying vec3 v_face;
varying vec4 v_pos;

void vertex() {
	v_inst = INSTANCE_CUSTOM.xyz;
	v_wear = vec2(floor(COLOR.a) / 20.0, fract(COLOR.a));
	v_kind = UV2.x;
	v_own = VERTEX; v_face = NORMAL;
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
	v_pos = vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		int kind = int(v_kind + 0.5);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		bool dead = v_wear.x > 1.5;
		// Two noises laid over the shape: from the side where it faces there, from above elsewhere.
		vec2 q = abs(v_face.z) > 0.7 ? v_own.xy : abs(v_face.x) > 0.8 ? v_own.zy + 3.0 : v_own.xz;
		float fine = texture(wx_noise, q * 1.7).r, mid = texture(wx_noise, q * 0.31 + 0.37).r;
		vec3 albedo; float r = 0.86, m = 0.0, gloss = 0.1;
		vec3 glow = vec3(0.0);
		if (kind == 0) {
			// Three colours in large soft-edged patches that run over the edges of the plates.
			vec2 c = v_own.xz * 0.15 + v_own.yy * vec2(0.12, 0.17);
			float a = texture(wx_noise, c).r + (fine - 0.5) * 0.025, b = texture(wx_noise, c * 1.15 + vec2(0.41, 0.73)).r + (fine - 0.5) * 0.025;
			albedo = COLOR.rgb * vec3(0.72, 0.76, 0.72);
			albedo = mix(albedo, vec3(0.105, 0.064, 0.038), smoothstep(0.525, 0.54, a));
			albedo = mix(albedo, vec3(0.024, 0.026, 0.025), smoothstep(0.56, 0.575, b));
			albedo *= 0.8 + 0.4 * mid;
			float bare = UV.x * smoothstep(0.42, 0.62, fine * 0.6 + mid * 0.4);
			albedo = mix(albedo, vec3(0.20, 0.195, 0.18), bare * 0.55); m = bare * 0.4; r = mix(0.82, 0.55, bare);
		} else if (kind == 1) { albedo = vec3(0.055, 0.052, 0.048) * (0.7 + 0.6 * fine); r = 0.6; m = 0.45; gloss = 0.3; }
		else if (kind == 2) { albedo = vec3(0.022); r = 0.95; }
		else if (kind == 3) {
			// Links: a bar across each, two rubber pads, a horn in the middle, pins at the ends.
			float at = (UV.x + v_inst.x) / LINK, p = fract(at), w = UV.y, px = fwidth(at);
			float seen = 1.0 - smoothstep(0.25, 0.7, px);
			float gap = 1.0 - smoothstep(0.05, 0.05 + px + 0.02, min(p, 1.0 - p));
			float pad = step(0.16, p) * step(p, 0.84) * (step(0.07, w) * step(w, 0.44) + step(0.56, w) * step(w, 0.93));
			albedo = mix(vec3(0.085, 0.078, 0.07), vec3(0.028, 0.027, 0.026), pad) * (0.75 + 0.5 * fine);
			albedo = mix(albedo, vec3(0.006), gap * 0.9);
			albedo = mix(vec3(0.04, 0.037, 0.034), albedo, seen);
			// The pads stand out: their front and back edges catch the light.
			vec3 along = normalize(cross(v_face, vec3(0.0, 0.0, 1.0)) + vec3(1e-4)), over = normalize((MODEL_MATRIX * vec4(along, 0.0)).xyz);
			float edge = (smoothstep(0.08, 0.14, p) - smoothstep(0.14, 0.2, p)) - (smoothstep(0.8, 0.86, p) - smoothstep(0.86, 0.92, p));
			if (abs(v_face.z) < 0.5) n = normalize(n + over * edge * 0.8 * seen);
			r = 0.7; m = 0.3 * (1.0 - pad); gloss = 0.15;
		}
		else if (kind == 4) { albedo = vec3(0.012, 0.022, 0.028); r = 0.12; m = 0.2; gloss = 1.0; }
		else if (kind == 5) { albedo = vec3(0.55, 0.56, 0.52); r = 0.2; gloss = 0.8; glow = vec3(3.2, 3.0, 2.5) * v_inst.y; }
		else if (kind == 6) { albedo = vec3(0.22, 0.012, 0.01); r = 0.3; gloss = 0.6; glow = vec3(3.0, 0.1, 0.05) * v_inst.z; }
		else if (kind == 7) { albedo = vec3(0.007); r = 1.0; gloss = 0.0; }
		else { albedo = vec3(0.125, 0.112, 0.072) * (0.65 + 0.7 * fine) * (0.85 + 0.3 * step(0.5, fract(v_own.y * 9.0))); r = 0.95; gloss = 0.0; }
		// Mud from the tracks, dust on what lies flat, streaks of rust under the hooks and hatches.
		float low = 1.0 - smoothstep(0.35, 1.35, v_own.y + (mid - 0.5) * 0.9), flat_ = smoothstep(0.5, 0.95, v_face.y);
		float dirt = clamp((low * 0.85 + flat_ * 0.22 * smoothstep(0.35, 0.7, mid)) * (0.55 + 0.9 * fine) * min(v_wear.x, 1.0), 0.0, 0.9);
		if (kind == 4 || kind == 5 || kind == 6) dirt *= 0.35;
		albedo = mix(albedo, vec3(0.135, 0.105, 0.07) * (0.7 + 0.6 * fine), dirt * 0.75);
		float rust = v_wear.y * (1.0 - flat_) * smoothstep(0.55, 0.75, texture(wx_noise, vec2(q.x * 2.7, q.y * 0.35)).r) * float(kind == 0 || kind == 1);
		albedo = mix(albedo, vec3(0.16, 0.07, 0.03), rust * 0.6);
		m *= 1.0 - max(dirt, rust); r = mix(r, 0.95, max(dirt, rust)); gloss *= 1.0 - max(dirt, rust);
		if (dead) { albedo = albedo * 0.2 + vec3(0.012) * (0.5 + fine); m = 0.0; r = 0.95; gloss = 0.0; glow = vec3(0.0); }
		vec2 pw = wx_surface(albedo, r, m, n, v_pos.xyz, v_pos.w, 0.5, 0.0, 0.0, 0.9, -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = m; SPECULAR = 0.4;
		vec3 lit = light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
		SKY_LIGHT(lit);
		vec3 e = albedo * (1.0 - m) * lit * SKY_PART + wx_reflect(pw, n, view, v_pos.xyz) + sky_in(gloss, n, view);
		EMISSION = to_output(max(e, glow));
	}
}
