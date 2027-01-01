// Sculpted vehicles (assets/models/vehicles.glb) with their painted sheets (tools/build-models.py).
// UV: the place on the sheet, UV2.x: 0 painted, 1 the underside. Per instance: COLOR.rgb the paint,
// COLOR.a the wear as in vehicle.gdshader; CUSTOM the layer (a quarter more: with a driver), how bright the tail lamps are (1: brakes),
// (an eighth more: the front windows are down),
// (16 more: police, ambulance or fire engine in the paint of the country, tools/build-liveries.py),
// the headlamps (-1: the vehicle is turned round, its front lamps are red), indicator (-1 left, 1 right, 1.5 both).
shader_type spatial;
render_mode diffuse_lambert;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "scaled.gdshaderinc"
#include "lacquer.gdshaderinc"
#include "paint.gdshaderinc"
uniform sampler2DArray skin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray livery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray mask : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_disable;      // slopes to the right and down on the sheet, 0.5: flat
uniform bool fine = false;     // there is one
varying flat vec4 v_inst;
varying flat vec3 v_wear;
varying flat vec4 v_trim;      // extra paint: 0 none, 1 stripes, 2 lower half, 3 roof; its colour
varying vec3 v_own;            // place on the vehicle
varying vec4 v_pos;
varying flat float v_dice;     // who sits in it
#include "doors.gdshaderinc"
varying flat int v_door;       // see not_here
varying flat int v_glass;      // Body::glass: windscreen 1 cracked, 2 gone; 4 rear, 8 left, 16 right gone
varying flat float v_down;     // 1: the front windows are wound down
varying vec4 v_face;           // which way this looks on the vehicle; how dented it is
varying flat vec4 v_dead;      // dents at the four lamps: front left, right, rear right, left
varying vec3 v_eye;            // the camera as the vehicle sees it

float hash1(float n) { return fract(sin(n * 91.3458) * 47453.5453); }

void vertex() {
	v_inst = INSTANCE_CUSTOM;
	int zones, glass;
	v_door = unpack_damage(v_inst, zones, glass); v_glass = glass;
	v_down = step(0.3, fract(v_inst.x)); v_inst.x -= 0.125 * v_down;
	v_wear = vec3(floor(COLOR.a) / 20.0, fract(COLOR.a), UV2.x);
	v_own = VERTEX;
	int layer = int(v_inst.x + 0.5) % 16;
	float amount;
	v_face = vec4(NORMAL, 0.0);
	VERTEX = crumple(VERTEX, layer, zones, fract(dot(COLOR.rgb, vec3(3.1, 5.7, 9.3))), amount);
	v_face.w = amount;
	v_dead = vec4(zone(zones, 0), zone(zones, 1), zone(zones, 4), zone(zones, 5));
	float h = hash1(dot(COLOR, vec4(3.1, 5.7, 9.3, 1.7))), hi = max(COLOR.r, max(COLOR.g, COLOR.b)), lo = min(COLOR.r, min(COLOR.g, COLOR.b));
	v_trim = vec4(0.0);
	if (lx_fleet == 0 && (v_inst.x < 4.5 || v_inst.x > 10.5 && v_inst.x < 15.5) && hi - lo > 0.12 * hi && h < 0.3) v_trim = vec4(floor(h * 10.0) + 1.0, hash1(h * 77.0) < 0.55 ? vec3(0.8, 0.78, 0.72) : vec3(0.025, 0.026, 0.03));
	v_dice = hash1(dot(COLOR.rgb, vec3(3.1, 5.7, 9.3)) + floor(COLOR.a) * 0.37 + v_inst.x);
	v_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
	v_pos = vec4((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

// The paint of a vehicle on duty. The left side shows the sheet mirrored: where the word is, turn it round.
vec3 duty_paint(int layer, vec2 uv, vec3 own, vec2 dx, vec2 dy) {
	// Middle and half length of the word, from and up to which height (WORDS in the tool), length of the vehicle.
	vec4 w = layer == 5 ? vec4(0.0, 0.92, 0.55, 0.78) : layer == 10 ? vec4(-1.3, 1.2, 1.18, 1.92) : vec4(0.15, 0.43, 1.05, 1.36);
	float len = layer == 5 ? 4.6 : layer == 10 ? 5.35 : 2.3;
	if (own.z < 0.0 && uv.y < 0.334 && abs(own.x - w.x) < w.y && own.y > w.z && own.y < w.w) uv.x = 2.0 * (5.0 + (w.x / len + 0.5) * 1014.0) / 1024.0 - uv.x;
	return to_linear(textureGrad(livery, vec3(uv, layer == 5 ? 0.0 : layer == 10 ? 1.0 : 2.0), dx, dy).rgb);
}
// How far a ray from o along d is to a lump round c, 9 where it misses; n: which way that looks.
float lump(vec3 o, vec3 d, vec3 c, vec3 r, float best, inout vec3 n) {
	vec3 p = (o - c) / r, q = d / r;
	float a = dot(q, q), b = dot(p, q), k = b * b - a * (dot(p, p) - 1.0);
	if (k < 0.0) return best;
	float t = (-b - sqrt(k)) / a;
	if (t < 0.0 || t > best) return best;
	n = normalize((p + q * t) / r);
	return t;
}
float crate(vec3 o, vec3 d, vec3 c, vec3 r, float best, inout vec3 n) {
	vec3 i = 1.0 / d, a = (c - o) * i, b = abs(r * i), lo = a - b, hi = a + b;
	float t = max(lo.x, max(lo.y, lo.z)), u = min(hi.x, min(hi.y, hi.z));
	if (t > u || t < 0.0 || t > best) return best;
	n = -sign(d) * step(lo.yzx, lo.xyz) * step(lo.zxy, lo.xyz);
	return t;
}
// What is behind the glass: seats, dashboard, wheel and who sits there. o, d: in metres on the vehicle; rgb, a: its share.
vec4 cabin(vec3 o, vec3 d, int layer, bool manned, float dice) {
	bool van = layer == 6 || layer == 10;
	if (layer > 6 && !van && (layer < 11 || lx_fleet > 0)) return vec4(0.0);
	d = mix(d, vec3(1e-3), lessThan(abs(d), vec3(1e-3)));
	vec3 s = van ? vec3(0.62, 0.98, 0.42) : layer == 3 ? vec3(-0.1, 0.74, 0.37) : layer == 13 ? vec3(-0.32, 0.5, 0.36) : vec3(-0.16, 0.6, 0.36);        // front seat
	if (lx_fleet > 0) s = van ? vec3(0.14, 0.74, 0.36) : layer == 4 ? vec3(-0.84, 0.58, 0.32) : vec3(-0.26, 0.66, 0.33);
	float t = 9.0; vec3 n = vec3(0.0, 1.0, 0.0), col = vec3(0.0), leather = dice < 0.4 ? vec3(0.03) : dice < 0.7 ? vec3(0.16, 0.1, 0.06) : vec3(0.12, 0.125, 0.13);
	vec3 m = vec3(o.xy, -o.z), e = vec3(d.xy, -d.z);        // the right half is the left one mirrored
	float u = min(crate(o, d, s + vec3(0.0, -0.05, 0.0), vec3(0.26, 0.07, 0.24), t, n), t);
	u = crate(m, e, s + vec3(0.0, -0.05, 0.0), vec3(0.26, 0.07, 0.24), u, n);
	vec3 b = s + vec3(-0.27, 0.24, 0.0);
	u = lump(o, d, b, vec3(0.1, 0.34, 0.27), u, n); u = lump(m, e, b, vec3(0.1, 0.34, 0.27), u, n);
	u = lump(o, d, b + vec3(-0.02, 0.4, 0.0), vec3(0.06, 0.1, 0.13), u, n); u = lump(m, e, b + vec3(-0.02, 0.4, 0.0), vec3(0.06, 0.1, 0.13), u, n);
	if (!van) { u = crate(o, d, vec3(s.x - 0.78, s.y - 0.04, 0.0), vec3(0.24, 0.08, 0.6), u, n); u = crate(o, d, vec3(s.x - 1.02, s.y + 0.2, 0.0), vec3(0.06, 0.24, 0.6), u, n); }
	if (u < t) { t = u; col = leather; }
	u = crate(o, d, vec3(s.x + 0.95, s.y + 0.16, 0.0), vec3(0.2, 0.12, 0.7), t, n);
	if (u < t) { t = u; col = vec3(0.025); }
	if (manned) {
		vec3 z = s * vec3(1.0, 1.0, -1.0);         // at the left; whose car it is decides about the passenger
		bool two = fract(dice * 17.0) < 0.3;
		vec3 shirt = 0.03 + 0.2 * vec3(fract(dice * 31.0), fract(dice * 47.0), fract(dice * 59.0)), tone = mix(vec3(0.5, 0.3, 0.2), vec3(0.13, 0.07, 0.045), step(0.75, fract(dice * 71.0)));
		if (layer == 5) shirt = vec3(0.016, 0.034, 0.112);
		u = lump(o, d, z + vec3(-0.1, 0.27, 0.0), vec3(0.14, 0.32, 0.22), t, n); if (two) u = lump(m, e, z + vec3(-0.1, 0.27, 0.0), vec3(0.14, 0.32, 0.22), u, n);
		u = lump(o, d, z + vec3(0.18, 0.22, -0.17), vec3(0.3, 0.06, 0.06), u, n); u = lump(o, d, z + vec3(0.18, 0.22, 0.17), vec3(0.3, 0.06, 0.06), u, n);
		if (u < t) { t = u; col = shirt; }
		u = lump(o, d, z + vec3(-0.04, 0.67, 0.0), vec3(0.1, 0.13, 0.085), t, n); if (two) u = lump(m, e, z + vec3(-0.04, 0.67, 0.0), vec3(0.1, 0.13, 0.085), u, n);
		if (u < t) { t = u; vec3 p = o + d * t; col = p.y > z.y + 0.71 || p.x < z.x - 0.08 ? vec3(0.03, 0.02, 0.014) : tone; }
	}
	if (t > 8.0) return vec4(0.012, 0.013, 0.014, 0.75);
	return vec4(col * (0.45 + 0.55 * max(n.y, 0.0) + 0.2 * max(n.x, 0.0)), 1.0);
}

// Gaps, lamps, glass and handles stand out or lie deeper. n, p: in the world.
vec3 embossed(vec3 n, vec3 p, vec3 uv) {
	vec2 s = texture(relief, uv).rg * 2.0 - 1.004;
	vec3 px = dFdx(p), py = dFdy(p); vec2 ux = dFdx(uv.xy), uy = dFdy(uv.xy);
	float d = ux.x * uy.y - ux.y * uy.x;
	if (dot(s, s) < 0.0004 || abs(d) < 1e-14) return n;
	vec3 right = normalize((px * uy.y - py * ux.y) * sign(d)), down = normalize((py * ux.x - px * uy.x) * sign(d));
	return normalize(n - (right * s.x + down * s.y) * 0.9);
}
void fragment() {
	if (v_door > 0 && not_here(v_own, int(v_inst.x + 0.5) % 16, v_door)) discard;
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		bool duty = v_inst.x > 15.5;
		int kind = int(v_inst.x + 0.5) % 16;
		vec3 uv = vec3(UV, duty ? (kind == 5 ? 0.0 : kind == 10 ? 6.0 : 8.0) : float(kind));
		vec3 det = to_linear(texture(skin, uv).rgb);
		vec4 msk = texture(mask, uv);
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 paint = COLOR.rgb;
		float trim = 0.0;
		if (v_trim.x > 2.5) trim = smoothstep(1.12, 1.14, v_own.y);
		else if (v_trim.x > 1.5) trim = 1.0 - smoothstep(0.56, 0.57, v_own.y);
		else if (v_trim.x > 0.5) { float a = abs(v_own.z); trim = smoothstep(0.05, 0.06, a) * (1.0 - smoothstep(0.24, 0.25, a)) * smoothstep(0.35, 0.6, n.y + 0.4 * abs(n.x)); }
		paint = duty ? duty_paint(kind, UV, v_own, dFdx(UV), dFdy(UV)) * 1.2 : mix(paint, v_trim.yzw, trim);
		if (fine && v_wear.z < 0.5) n = embossed(n, v_pos.xyz, uv);
		// Bent metal has edges, and the paint does not stay on them.
		float bent = v_face.w, scar = 0.0;
		if (bent > 0.03) {
			vec3 k = cross(dFdx(v_pos.xyz), dFdy(v_pos.xyz));
			k = normalize(k) * (dot(k, n) < 0.0 ? -1.0 : 1.0);
			n = normalize(mix(n, k, min(0.85, bent * 1.6)));
			vec2 q = abs(v_face.z) > 0.6 ? v_own.xy : v_own.zy + v_own.x;
			scar = smoothstep(0.66, 0.74, texture(wx_noise, q * vec2(0.45, 3.1)).r * 0.6 + texture(wx_noise, q * 0.8).r * 0.2 + min(bent, 0.75) * 0.36) * msk.r;
		}
		float dirt, rust, r = 0.42, m = 0.12;
		vec3 albedo = worn_paint(det, vec3(msk.rg, msk.b * smoothstep(0.7, 1.0, msk.r)), paint, v_wear.xy, dirt, rust);
		float lamp = v_wear.x > 1.5 ? 0.0 : 1.0 - msk.a;
		float clean = v_wear.x > 1.5 ? 0.0 : 1.0 - max(dirt, rust);
		float pane = (1.0 - msk.r) * smoothstep(0.4, 0.9, msk.b);
		albedo = mix(albedo, vec3(0.2, 0.2, 0.21), scar * 0.8); clean *= 1.0 - scar;
		float dead = v_own.x > 0.0 ? (v_own.z < 0.0 ? v_dead.x : v_dead.y) : (v_own.z > 0.0 ? v_dead.z : v_dead.w);
		if (dead > 0.5 && lamp > 0.0) { albedo *= 0.25; lamp = 0.0; clean = 0.0; }
		if (v_wear.z > 0.5) { albedo = vec3(0.012); clean = 0.0; lamp = 0.0; pane = 0.0; }
		// Broken glass: a web round where a head was, or nothing but splinters in the frame.
		float web = 0.0;
		if (v_down > 0.5 && pane > 0.01 && abs(v_face.z) > 0.5 && v_wear.x < 1.5 && in_panel(v_own, kind, v_own.z < 0.0 ? 1 : 2)) {
			// Wound down: nothing between the street and who sits there.
			if (v_door >= 128) discard;
			vec3 d = normalize(v_own - v_eye);
			vec4 c = cabin(v_own, d, kind, true, v_dice);
			if (c.a < 0.9) {       // past everybody: the far door, and daylight in its window
				vec3 q = v_own + d * (1.5 / max(abs(d.z), 0.05));
				float sill = RAKE[kind + 15 * lx_fleet].x;
				c.rgb = mix(vec3(0.02), vec3(0.17, 0.19, 0.2), smoothstep(sill, sill + 0.02, q.y) * (1.0 - smoothstep(DOOR[kind + 15 * lx_fleet].w - 0.1, DOOR[kind + 15 * lx_fleet].w - 0.07, q.y)) * step(DOOR[kind + 15 * lx_fleet].x + 0.05, q.x));
			}
			albedo = mix(albedo, c.rgb, pane); clean *= 1.0 - pane; pane = 0.0; r = 0.9;
		}
		if (v_glass > 0 && pane > 0.01) {
			bool flank = abs(v_face.z) > 0.6;
			int state = flank ? ((v_glass >> (v_face.z < 0.0 ? 3 : 4) & 1) * 2) : v_face.x > 0.0 ? v_glass & 3 : (v_glass >> 2 & 1) * 2;
			if (state == 1) {
				vec2 q = vec2(v_own.z + 0.34, v_own.y - (lx_fleet > 0 && kind < 7 ? (kind == 4 ? 1.18 : 1.26) : kind == 3 ? 1.34 : kind == 6 || kind == 10 ? 1.5 : kind == 7 ? 1.9 : kind == 8 ? 2.1 : 1.16)) * vec2(1.0, 1.5);
				float a = atan(q.y, q.x) / TAU, d = length(q), w = texture(wx_noise, q * 0.13).r;
				float ray = abs(fract(a * 13.0 + (w - 0.5) * 1.3) - 0.5) * d * TAU / 13.0, ring = abs(fract(d * 8.0 + 0.45 * hash1(floor(a * 13.0 + (w - 0.5) * 1.3))) - 0.5) / 8.0;
				float px = fwidth(d) * 0.6 + 0.0012;
				web = max(1.0 - smoothstep(px, px * 2.0, ray), (1.0 - smoothstep(px, px * 2.0, ring)) * (1.0 - smoothstep(0.35, 0.6, d))) * (1.0 - 0.6 * smoothstep(0.3, 1.0, d));
				web = max(web, 1.0 - smoothstep(0.03, 0.1, d)) * 0.85;
			} else if (state >= 2) {
				float left = texture(wx_noise, (flank ? v_own.xy : v_own.zy) * 1.9).r;
				if (left < 0.66) {
					if (v_door >= 128) discard;
					vec4 c = v_wear.x < 1.5 ? cabin(v_own, normalize(v_own - v_eye), kind, fract(v_inst.x) > 0.1, v_dice) : vec4(0.0);
					albedo = mix(albedo, c.a > 0.0 ? c.rgb : vec3(0.008), pane); clean *= 1.0 - pane; pane = 0.0; r = 0.9;
				} else web = 0.5;
			}
		}
		if (v_door >= 128) albedo = mix(albedo, vec3(0.02), pane);
		else if (pane > 0.01 && v_wear.x < 1.5) {
			vec4 c = cabin(v_own, normalize(v_own - v_eye), kind, fract(v_inst.x) > 0.1, v_dice);
			albedo = mix(albedo, c.rgb * 1.3 + albedo * 0.2, c.a * pane * (1.0 - dirt));
		}
		// Wipers, two side by side, and the drops they have not reached. Rail cars have none. Who drives keeps
		// the glass free of snow, in front as far as the wipers reach; on a parked car it stays.
		bool driven = fract(v_inst.x) > 0.1 && v_wear.x < 1.5;
		float clear = driven ? pane : 0.0, fall = max(wx_rain, 0.6 * wx_fall);
		if ((fall > 0.05 || wx_snow > 0.02) && pane > 0.01 && v_face.x > 0.2 && abs(v_face.z) < 0.6 && driven && (v_glass & 3) < 2) {
			bool big = kind > 5 && kind < 11;
			float yc = lx_fleet > 0 && kind < 7 ? (kind == 4 ? 1.18 : 1.26) : kind == 3 ? 1.34 : kind == 6 || kind == 10 ? 1.5 : kind == 7 ? 1.9 : kind == 8 ? 2.1 : 1.16, len = big ? 0.85 : 0.56;
			vec2 q = vec2(v_own.z, (v_own.y - yc) * 1.5 + (big ? 0.45 : 0.36));
			float a = mix(0.06, 1.75, 0.5 - 0.5 * cos(fall > 0.05 ? wx_time * (2.2 + 3.0 * fall) + v_dice * 6.0 : 0.0)), swept = 0.0, blade = 0.0;
			for (int i = 0; i < 2; i++) {
				vec2 p = q - vec2(big ? (i == 0 ? -0.9 : 0.02) : (i == 0 ? -0.62 : -0.02), 0.0);
				float along = dot(p, vec2(cos(a), sin(a))), off = abs(p.y * cos(a) - p.x * sin(a)), d = length(p), t = atan(p.y, p.x), w = max(fwidth(off), 0.004);
				blade = max(blade, (1.0 - smoothstep(0.008, 0.008 + w, off)) * step(0.0, along) * step(along, len));
				swept = max(swept, step(d, len) * step(0.12, d) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(1.75, 1.8, t)));
			}
			float drops = smoothstep(0.52, 0.72, texture(wx_noise, q * 2.3 + vec2(0.0, 0.03) * wx_time).r) * wx_rain;
			albedo = mix(albedo, vec3(0.34, 0.37, 0.39), pane * drops * mix(0.55, 0.10, swept));
			albedo = mix(albedo, vec3(0.008), blade * pane);
			// What the blades push down lies at the foot of the glass.
			clear = pane * max(swept, smoothstep(-0.03, 0.09, q.y - 0.14 * texture(wx_noise, vec2(q.x * 1.7, v_dice)).r));
		}
		albedo = mix(albedo, vec3(0.62, 0.68, 0.68), web * 0.75 * pane);
		r = mix(mix(0.75, r, msk.r), 0.08 + 0.5 * web, pane);
		r = mix(r, 0.95, max(dirt * 0.8, rust));
		m *= clean;
		vec2 pw = wx_surface(albedo, r, m, n, v_pos.xyz, v_pos.w, 0.5, 0.0, 0.0, 0.9 * (1.0 - clear), -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = r; METALLIC = m; SPECULAR = mix(0.5, 0.8, pane);
		SKY_LIGHT(light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
		vec3 e = albedo * (1.0 - m) * light_in(n, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * SKY_PART + wx_reflect(pw, n, view, v_pos.xyz) + sky_in(clean * mix(0.12, 1.0, max(msk.r, pane)) * (1.0 + 1.4 * pane), n, view);
		if (lamp > 0.02) {
			// White, red or orange glass: each has its own switch.
			float red = step(det.g * 4.0, det.r), orange = (1.0 - red) * step(det.b * 3.0, det.r), white = 1.0 - max(red, orange);
			float side = abs(v_inst.w) > 1.2 ? 1.0 : step(0.0, v_own.z * v_inst.w) * abs(v_inst.w);
			vec3 glow = white * (v_inst.z > 0.0 ? vec3(3.2, 3.0, 2.5) * v_inst.z : -v_inst.z * vec3(1.8, 0.05, 0.03)) + red * (lx_fleet > 0 ? vec3(2.0, 0.04, 0.02) : vec3(3.4, 0.12, 0.05)) * v_inst.y + orange * vec3(3.4, 1.1, 0.06) * side;
			e = mix(e, max(e, glow * (0.25 + 0.75 * lamp)), smoothstep(0.02, 0.3, lamp));
		}
		// Buses and trams of Nocturne have their lamps on inside, brightest under the roof.
		if (lx_fleet > 0 && (kind == 7 || kind == 9 || kind == 11) && v_wear.x < 1.5) e += pane * vec3(1.0, 0.60, 0.27) * (0.25 + 0.75 * smoothstep(1.4, 2.5, v_own.y)) * (0.35 + 0.35 * lx_night);
		if (lx_fleet > 0) e += pt_figure(albedo, n, abs(dot(n, view))) * 0.3 * clean;      // black paint against a black street: its edges catch the light of the city
		EMISSION = to_output(e);
	}
}
