// Smoke, fire, sparks, scraps, blast rings, burns (scripts/game/particles.gd). Nothing is moved by the
// CPU: an instance holds how a particle started, the vertex shader works out where it is now.
// Matrix: x velocity; y size at first, size at last, time of birth; z drag, rise (m/s), life; origin.
// CUSTOM: kind, seed, height above the ground at the start, heat. COLOR: linear tint, opacity.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "light.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float clock = 0.0;
const int SMOKE = 0, FIRE = 1, SPARK = 2, SCRAP = 3, RING = 4, BURN = 5, FLASH = 6, DROP = 7, FOAM = 8, SHOCK = 9, EMBER = 10, STAR = 11;
varying flat vec4 v_what;      // kind, seed, age 0..1, heat
varying flat float v_t;
varying vec2 v_at;             // place on the particle, unturned

void vertex() {
	vec4 par = INSTANCE_CUSTOM;
	vec3 v0 = MODEL_MATRIX[0].xyz, p0 = MODEL_MATRIX[3].xyz, sz = MODEL_MATRIX[1].xyz, mv = MODEL_MATRIX[2].xyz;
	int kind = int(par.x + 0.5);
	bool drawn = max(wx_inked, wx_ink_moves) > 0.5;                         // held for a twelfth of a second, like everything on the pages
	float t = clock - sz.z; if (drawn && t >= 0.0) t = floor(t * 12.0) / 12.0 + 0.01;
	float k = t / max(mv.z, 0.001);
	v_what = vec4(par.x, par.y, k, par.w); v_t = t;
	v_at = VERTEX.xy;
	if (k < 0.0 || k >= 1.0 || lx_semantic > 0.5) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	else {
		vec3 p = p0, v = v0;
		if (kind == SPARK || kind == SCRAP || kind == DROP) {
			// Thrown, until it meets the ground; there it lies.
			float fall = 9.8, land = (v0.y + sqrt(max(0.0, v0.y * v0.y + 2.0 * fall * par.z))) / fall, u = min(t, land);
			p += v0 * u; p.y -= 0.5 * fall * u * u;
			v = t < land ? v0 - vec3(0.0, fall * u, 0.0) : vec3(0.0);
			p.y += 0.04;
			if (kind == DROP && t >= land) sz = vec3(0.0);      // back in the water
		} else {
			float d = max(mv.x, 0.01);
			p += v0 * (1.0 - exp(-d * t)) / d;
			// Rising, and carried off by a light wind the higher it gets.
			p += vec3(0.35, 1.0, 0.2) * mv.y * t * vec3(k, 1.0, k);
			if (kind == EMBER) p += 0.5 * k * vec3(sin(t * 3.1 + par.y * 40.0), 0.6 * sin(t * 2.3 + par.y * 71.0), cos(t * 2.7 + par.y * 55.0));
			p.y = max(p.y, p0.y - par.z + 0.05);
		}
		float size = mix(sz.x, sz.y, kind == RING || kind == FOAM || kind == SHOCK ? 1.0 - pow(1.0 - k, 3.0) : 1.0 - (1.0 - k) * (1.0 - k));
		if (drawn && kind == SMOKE && par.w < 0.0) size *= 0.38;      // the wisp at a muzzle: solid in ink, so small
		vec3 right = INV_VIEW_MATRIX[0].xyz, up = INV_VIEW_MATRIX[1].xyz, eye = normalize(CAMERA_POSITION_WORLD - p);
		vec2 c = VERTEX.xy * size;
		float lift = size * (kind == FLASH || kind == SHOCK ? 2.5 : 0.7);        // not cut off by the ground it lights
		if (kind == SPARK || kind == DROP) {
			float fast = length(v);
			up = fast > 0.1 ? v / fast : vec3(1.0, 0.0, 0.0);
			right = normalize(cross(up, eye) + vec3(1e-4));
			c = VERTEX.xy * vec2(size, size + fast * 0.022);
		} else if (kind == RING || kind == BURN || kind == FOAM) { right = vec3(1.0, 0.0, 0.0); up = vec3(0.0, 0.0, 1.0); lift = kind == RING ? 0.4 : 0.12; }
		if (kind != SPARK && kind != DROP) {
			float a = par.y * 6.2832 + (kind == SCRAP ? 9.0 * length(v0) / 8.0 * min(t, 1.2) : kind == SMOKE || kind == FIRE ? (par.y - 0.5) * 1.6 * t : 0.0), s = sin(a), q = cos(a);
			c = vec2(c.x * q - c.y * s, c.x * s + c.y * q);
			if (kind == SCRAP) c.y *= 0.5 + 0.5 * abs(cos(a * 1.7));
		}
		vec3 w = p + right * c.x + up * c.y;
		// Drawn where it is, but tested as if it were nearer: no hard line where it meets the street.
		vec4 at = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0), near = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w + eye * lift, 1.0);
		at.z = near.z / near.w * at.w;
		POSITION = at;
	}
}

vec3 burning(float q) {        // dark red, orange, yellow, nearly white
	vec3 c = mix(vec3(0.25, 0.012, 0.0), vec3(1.6, 0.24, 0.015), smoothstep(0.0, 0.35, q));
	c = mix(c, vec3(2.5, 0.8, 0.08), smoothstep(0.3, 0.65, q));
	return mix(c, vec3(3.4, 2.1, 0.7), smoothstep(0.65, 1.0, q));
}
// The same as shapes with an edge: paper, red and black instead of glow.
vec4 drawn(int kind, float k, float r, float n, float seed, float heat, float opacity, vec3 tint) {
	const vec3 INK = vec3(0.003, 0.002, 0.004), RED = vec3(0.62, 0.012, 0.008), DARK = vec3(0.12, 0.004, 0.004), BONE = vec3(1.1, 0.95, 0.75);
	float a = atan(v_at.y, v_at.x);
	if (kind == FIRE) {
		// A cloud of round lumps, or late in its life tongues: a bone heart, red around it, a black edge.
		float lump = abs(sin(a * 3.0 + seed * 30.0)) * 0.16 + n * 0.35, body = 0.98 - r - lump - 0.75 * k * k;
		if (body < 0.0) return vec4(0.0);
		return vec4(body < 0.07 ? INK : body < 0.30 + 0.7 * k ? RED : BONE, 1.0);
	}
	if (kind == SMOKE) {
		float lump = abs(sin(a * 3.5 + seed * 40.0)) * 0.14 + n * 0.30, body = 0.95 - r - lump - 0.9 * k * k;
		// What is thin is not drawn at all.
		if (body < 0.0 || opacity < 0.16) return vec4(0.0);
		bool lit = dot(normalize(v_at + 0.001), vec2(-0.5, 0.86)) > 0.35 && body < 0.34 && body > 0.05;
		vec3 dark = mix(INK, vec3(0.03, 0.024, 0.045), step(0.05, tint.r)), light = heat * exp(-v_t * 2.0) > 0.12 ? RED : mix(vec3(0.05, 0.038, 0.075), vec3(0.80, 0.72, 0.60), step(0.2, tint.r));
		return vec4(lit ? light : dark, 1.0);
	}
	if (kind == FLASH) {
		// A star of splinters, no two of a length.
		float n0 = 11.0, s = a / 6.2832 * n0 + seed * 7.0, i = mod(floor(s), n0), f = abs(fract(s) - 0.5) * 2.0;
		float far = mix(0.62, 1.0, fract(sin(i * 12.99 + seed * 91.0) * 437.5)), edge = mix(far, 0.30, pow(f, 0.7));
		if (r > edge) return vec4(0.0);
		return vec4(r < edge * 0.62 ? BONE : RED, 1.0);
	}
	if (kind == SHOCK) return vec4(BONE, r > 0.93 && r < 0.99 && fract(a * 5.0 + seed * 9.0) > 0.35 && k < 0.7 ? 1.0 : 0.0);
	if (kind == RING) return vec4(INK, r > 0.80 + 0.12 * k && r < 0.96 && fract(a * 3.0 + n) > 0.25 && k < 0.7 && opacity > 0.16 ? 1.0 : 0.0);
	if (kind == SPARK) return vec4(k < 0.5 ? BONE : RED, abs(v_at.x) < 0.75 * (1.0 - abs(v_at.y)) && k < 0.85 ? 1.0 : 0.0);
	return vec4(DARK, -1.0);          // as it always was
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	int kind = int(v_what.x + 0.5);
	float k = v_what.z, r = length(v_at), seed = v_what.y, a = 0.0;
	vec3 c = vec3(0.0), add = vec3(0.0);
	vec2 q = v_at * 0.5;
	float n = texture(noise, q * 0.22 + vec2(seed * 7.0, seed * 3.0 - v_t * 0.035)).r * 0.62 + texture(noise, q * 0.6 + vec2(seed * 5.0 + v_t * 0.05, seed)).r * 0.38;
	n = (n - 0.5) * 1.7;
	vec4 d = max(wx_inked, wx_ink_moves) > 0.5 ? drawn(kind, k, r, n, seed, v_what.w, COLOR.a, COLOR.rgb) : vec4(-1.0);
	if (d.a >= 0.0) { if (d.a < 0.5) discard; ALBEDO = to_output(d.rgb); ALPHA = 1.0; }
	else {
	if (kind == SMOKE) {
		float curl = texture(noise, q * 1.3 + vec2(seed * 11.0, seed * 6.0 - v_t * 0.08)).r - 0.5;
		float body = 0.95 - r + n * (1.0 + 0.5 * k) + curl * (0.55 + 0.9 * k) - 0.42 * k;        // it frays as it thins
		n += curl * 0.6;
		a = smoothstep(0.0, 0.7, body) * smoothstep(1.0, 0.75, r) * smoothstep(0.0, 0.06, k) * pow(1.0 - k, 0.8) * COLOR.a;
		// A round, lumpy body, bright on top.
		vec3 m = normalize((INV_VIEW_MATRIX * vec4(v_at + n * 0.5, 0.75, 0.0)).xyz);
		c = COLOR.rgb * (hemisphere(m) * 1.1 + lx_sky * 1.3 * max(0.0, dot(m, normalize(vec3(-0.4, 0.8, 0.3))))) * (0.75 + 0.9 * n);
		add = burning(0.25 + 0.6 * body - 0.35 * k) * max(v_what.w, 0.0) * exp(-v_t * 3.2) * smoothstep(0.15, 0.8, body);
	} else if (kind == FIRE) {
		// Licking tongues: a finer noise that runs upward eats into the edge.
		float lick = texture(noise, q * 0.95 + vec2(seed * 9.0, seed * 2.0 - v_t * 0.5)).r - 0.5;
		float body = 1.0 - r * 1.05 + n * 1.0 + lick * 0.9 - 0.85 * k;
		a = smoothstep(0.0, 0.22, body) * smoothstep(1.0, 0.8, r) * smoothstep(0.0, 0.05, k) * (1.0 - k * k) * 0.8 * COLOR.a;
		c = burning(clamp(body * 0.85 - 0.45 * k, 0.0, 0.9)) * COLOR.rgb;
	} else if (kind == SPARK) {
		a = smoothstep(1.0, 0.2, abs(v_at.x)) * smoothstep(1.0, 0.3, abs(v_at.y)) * (1.0 - k * k) * COLOR.a;
		c = mix(vec3(4.0, 2.6, 1.0), vec3(1.8, 0.25, 0.02), k);
	} else if (kind == SCRAP) {
		a = step(max(abs(v_at.x) * (0.8 + seed * 0.7), abs(v_at.y + v_at.x * (seed - 0.5))) + 0.35 * n, 0.68) * smoothstep(1.0, 0.85, k);
		c = COLOR.rgb * hemisphere(vec3(0.0, 1.0, 0.0)) * 1.6;
		add = burning(0.3 + 0.3 * n) * v_what.w * exp(-v_t * 2.2);
	} else if (kind == DROP) {
		a = smoothstep(1.0, 0.3, abs(v_at.x)) * smoothstep(1.0, 0.4, abs(v_at.y)) * COLOR.a;
		c = COLOR.rgb * (hemisphere(vec3(0.0, 1.0, 0.0)) + 0.35 * lx_sky);
	} else if (kind == FOAM) {
		// A crest that runs outward over patches of froth.
		float froth = smoothstep(0.35, 0.8, n + 0.75 - r * 0.6 - k) * smoothstep(1.0, 0.7, r) * 0.7;
		a = max(froth, smoothstep(0.7, 0.9, r) * smoothstep(1.0, 0.92, r) * (0.7 + 0.8 * n)) * (1.0 - k) * COLOR.a;
		c = COLOR.rgb * hemisphere(vec3(0.0, 1.0, 0.0));
	} else if (kind == RING) {
		a = smoothstep(0.62, 0.9, r) * smoothstep(1.0, 0.92, r) * (1.0 - k) * (0.7 + 0.6 * n) * COLOR.a;
		c = COLOR.rgb * (hemisphere(vec3(0.0, 1.0, 0.0)) + v_what.w * vec3(1.6, 0.7, 0.2) * (1.0 - k));
	} else if (kind == SHOCK) {
		// Only a shimmer: brighter where its edge is thin.
		a = smoothstep(0.8, 0.96, r) * smoothstep(1.0, 0.97, r) * (1.0 - k) * (1.0 - k) * COLOR.a;
		c = COLOR.rgb;
	} else if (kind == EMBER) {
		a = smoothstep(1.0, 0.1, r) * (1.0 - k) * (0.6 + 0.4 * sin(v_t * 17.0 + seed * 90.0)) * COLOR.a;
		c = burning(0.75 - 0.5 * k);
	} else if (kind == STAR) {
		// Of a rocket: white at first, then its colour; at the end some flicker (heat).
		float spot = smoothstep(1.0, 0.0, r);
		a = spot * spot * (1.0 - k * k) * COLOR.a * mix(1.0, 0.45 + 0.55 * step(0.0, sin(v_t * 38.0 + seed * 90.0)), v_what.w * smoothstep(0.55, 0.8, k));
		c = mix(vec3(3.2), COLOR.rgb, smoothstep(0.0, 0.12, k + r * 0.12));
	} else if (kind == BURN) {
		a = smoothstep(0.0, 0.55, 1.0 - r + n * 0.6) * smoothstep(1.0, 0.8, r) * smoothstep(1.0, 0.8, k) * COLOR.a;
		c = COLOR.rgb * hemisphere(vec3(0.0, 1.0, 0.0));
		add = burning(0.3) * exp(-v_t * 0.9) * smoothstep(0.1, 0.9, n) * v_what.w;
	} else {
		float rays = pow(abs(cos(atan(v_at.y, v_at.x) * 2.5 + seed * 6.0)), 6.0);
		a = clamp(exp(-r * r * 5.0) + rays * exp(-r * 3.5) * 0.7, 0.0, 1.0) * smoothstep(1.0, 0.7, r) * (1.0 - k) * COLOR.a;
		c = COLOR.rgb;
	}
	a = clamp(a, 0.0, 1.0);
	// Colours are multiplied by the coverage already; what glows covers less than it adds.
	float glow = kind == FIRE ? 0.8 : kind == SPARK || kind == FLASH || kind == SHOCK || kind == EMBER || kind == STAR ? 0.0 : 1.0;
	ALBEDO = to_output(c + add) * a;
	ALPHA = a * glow;
	}
}
