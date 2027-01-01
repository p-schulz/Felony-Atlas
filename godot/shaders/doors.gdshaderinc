// What crashes and open doors do to the sculpted bodies. The code is made in AgentView::vehicle.
global uniform int lx_fleet;     // 0 the vehicles of today, 1 those of Nocturne: their own measures
// The front doors by layer, as DOORS in core/src/view/shapes.cpp: x from, to, height from, to; belt, how the front edge leans.
const vec4 DOOR[30] = { vec4(-0.01, 0.98, 0.30, 1.35), vec4(0.02, 1.04, 0.30, 1.37), vec4(-0.01, 0.98, 0.30, 1.37), vec4(-0.01, 1.0, 0.52, 1.56), vec4(-0.66, 0.86, 0.28, 1.20),
	vec4(-0.01, 0.98, 0.30, 1.35), vec4(0.01, 1.02, 0.42, 1.92), vec4(4.95, -0.2, 0.40, 2.62), vec4(-0.35, 0.95, 1.12, 2.62), vec4(1.1, -2.9, 0.42, 2.60),
	vec4(0.01, 1.02, 0.42, 1.92), vec4(0.0, 0.92, 0.34, 1.36), vec4(0.0, 0.92, 0.34, 1.36), vec4(-0.62, 0.62, 0.32, 1.22), vec4(-0.6, 1.0, 0.34, 1.35),
	// Nocturne (lx_fleet), the second table of shapes.cpp
	vec4(-0.16, 0.54, 0.60, 1.40), vec4(-0.41, 0.58, 0.60, 1.38), vec4(-0.17, 0.59, 0.60, 1.49), vec4(0.0), vec4(-1.02, -0.03, 0.60, 1.27), vec4(-0.11, 0.61, 0.60, 1.44), vec4(-0.34, 0.99, 0.62, 1.68), vec4(4.85, -0.20, 0.42, 2.60), vec4(-0.37, 0.93, 1.20, 2.60), vec4(1.10, -2.90, 0.42, 2.60), vec4(-0.34, 0.99, 0.62, 1.68), vec4(1.10, -2.90, 0.42, 2.60), vec4(0.0), vec4(0.0), vec4(0.0) };
const vec2 RAKE[30] = { vec2(0.93, 1.45), vec2(0.93, 1.5), vec2(0.93, 1.45), vec2(1.12, 1.35), vec2(0.90, 1.9), vec2(0.93, 1.45), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0),
	vec2(3.0, 0.0), vec2(0.95, 1.3), vec2(0.95, 1.3), vec2(0.90, 1.6), vec2(0.93, 1.4),
	// Nocturne (lx_fleet), the second table of shapes.cpp
	vec2(1.04, 0.6), vec2(1.04, 0.6), vec2(1.04, 0.6), vec2(3.0, 0.0), vec2(1.04, 0.9), vec2(1.04, 0.6), vec2(1.10, 0.5), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(1.10, 0.5), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0) };
// Bonnets: x from, to, height at both ends. Boots likewise, or a tailgate: hinge x, y, where the slope ends, from what height.
const vec4 LID[30] = { vec4(1.18, 2.1, 0.83, 0.69), vec4(1.24, 2.1, 0.83, 0.69), vec4(1.17, 2.1, 0.83, 0.69), vec4(1.2, 2.1, 0.97, 0.83), vec4(1.08, 2.05, 0.78, 0.61), vec4(1.18, 2.1, 0.83, 0.69),
	vec4(2.05, 2.5, 0.95, 0.84), vec4(99.0), vec4(99.0), vec4(99.0), vec4(2.05, 2.5, 0.95, 0.84), vec4(1.07, 2.23, 0.885, 0.83), vec4(1.07, 2.23, 0.885, 0.83), vec4(0.75, 2.23, 0.83, 0.78), vec4(1.14, 2.23, 0.865, 0.8),
	// Nocturne (lx_fleet), the second table of shapes.cpp
	vec4(0.70, 1.98, 0.92, 0.92), vec4(0.74, 1.98, 0.92, 0.92), vec4(0.74, 1.98, 0.92, 0.92), vec4(99.0), vec4(0.14, 2.0, 0.92, 0.92), vec4(0.76, 1.98, 0.92, 0.92), vec4(1.14, 2.3, 0.97, 0.97), vec4(99.0), vec4(99.0), vec4(99.0), vec4(1.14, 2.3, 0.97, 0.97), vec4(99.0), vec4(99.0), vec4(99.0), vec4(99.0) };
const vec4 BOOT[30] = { vec4(-2.2, -1.63, 0.86, 0.91), vec4(-1.72, 1.36, 1.0, 0.62), vec4(-1.98, 1.36, 1.05, 0.62), vec4(-1.96, 1.54, 1.17, 0.7), vec4(-2.2, -1.9, 0.86, 0.87), vec4(-2.2, -1.63, 0.86, 0.91),
	vec4(-2.5, 2.0, 1.9, 0.5), vec4(99.0), vec4(99.0), vec4(99.0), vec4(-2.5, 2.0, 1.9, 0.5), vec4(-2.2, -1.38, 0.88, 0.91), vec4(-2.1, 1.38, 1.02, 0.62), vec4(-2.2, -1.68, 0.825, 0.875), vec4(-1.62, 1.36, 0.99, 0.62),
	// Nocturne (lx_fleet), the second table of shapes.cpp
	vec4(-2.3, -1.68, 0.92, 0.94), vec4(-2.3, -1.66, 0.92, 0.94), vec4(-2.3, -1.80, 0.92, 0.94), vec4(99.0), vec4(-2.3, -1.70, 0.92, 0.94), vec4(-2.3, -1.66, 0.92, 0.94), vec4(-2.42, 1.88, 1.5, 0.6), vec4(99.0), vec4(99.0), vec4(99.0), vec4(-2.42, 1.88, 1.5, 0.6), vec4(99.0), vec4(99.0), vec4(99.0), vec4(99.0) };
bool in_panel(vec3 p, int kind, int i) {
	bool van = kind == 6 || kind == 10;
	int layer = kind + 15 * lx_fleet;
	if (i == 1 || i == 2) {
		vec4 d = DOOR[layer];
		return p.z * (i == 2 ? 1.0 : -1.0) > 0.4 && p.x > d.x && p.x < d.y - max(0.0, p.y - RAKE[layer].x) * RAKE[layer].y && p.y > d.z && p.y < d.w;
	}
	if (i == 0) { vec4 a = LID[layer]; return p.x > a.x && p.x < a.y && abs(p.z) < 0.72 && p.y > mix(a.z, a.w, (p.x - a.x) / (a.y - a.x)); }
	if (i == 3) {
		vec4 a = BOOT[layer];
		if (a.y < 0.0) return p.x > a.x && p.x < a.y && abs(p.z) < 0.7 && p.y > mix(a.z, a.w, (p.x - a.x) / (a.y - a.x));
		return p.y > a.w && p.y < a.y + 0.03 && abs(p.z) < (van ? 0.86 : 0.74) && p.x < mix(van ? -2.54 : -2.09, a.x, clamp((p.y - a.z) / (a.y - a.z), 0.0, 1.0)) + 0.03;
	}
	if (lx_fleet > 0) return p.y < 0.56 && (i == 4 ? p.x > (van ? 2.58 : 2.18) : p.x < (van ? -2.6 : -2.22));
	return p.y < (layer == 3 ? 0.68 : van ? 0.6 : layer == 4 ? 0.45 : 0.54) && (i == 4 ? p.x > (van ? 2.3 : 1.95) : p.x < (van ? -2.3 : -1.9));
}
// code: 10-30, 40-60 leaves so far apart on the left, right; 64 + a bit per panel that is not there; 128 + the only one that is.
bool not_here(vec3 p, int layer, int code) {
	if (code >= 128) return !in_panel(p, layer, code - 128);
	if (code >= 64) {
		for (int i = 0; i < 6; i++) if ((code >> i & 1) == 1 && in_panel(p, layer, i)) return true;
		return false;
	}
	vec4 d = DOOR[layer + 15 * lx_fleet];
	bool right = code >= 40;
	float w = (layer == 7 || lx_fleet > 0 ? 0.6 : 0.65) * float(code - (right ? 40 : 10)) / 20.0;
	return p.z * (right ? 1.0 : -1.0) > 0.7 && p.y > d.z && p.y < d.w && (abs(p.x - d.x) < w || abs(p.x - d.y) < w);
}
// Takes the instance value apart: leaves in `c` what it was without damage. Returns the code for not_here.
// zones: two bits per place round the body (Body::dents), glass: Body::glass.
int unpack_damage(inout vec4 c, out int zones, out int glass) {
	int code = int(floor((c.w + 2.0) / 4.0)); c.w -= 4.0 * float(code);
	int g = int(floor(c.x / 32.0)), n = int(floor(c.y / 2.0)), m = int(floor((c.z + 1.5) / 4.0));
	c.x -= 32.0 * float(g); c.y -= 2.0 * float(n); c.z -= 4.0 * float(m);
	if (c.y > 0.4 && c.y < 0.6) c.y = 0.45;
	zones = (n & 255) << 8 | m & 255; glass = g | (n >> 8 & 1) << 4;
	return code;
}
float dent_hash(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float dent_noise(vec3 p) {
	vec3 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); i += 57.0;
	return mix(mix(mix(dent_hash(i), dent_hash(i + vec3(1, 0, 0)), f.x), mix(dent_hash(i + vec3(0, 1, 0)), dent_hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(dent_hash(i + vec3(0, 0, 1)), dent_hash(i + vec3(1, 0, 1)), f.x), mix(dent_hash(i + vec3(0, 1, 1)), dent_hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float zone(int zones, int i) { return float(zones >> 2 * i & 3) / 3.0; }
// The bent sheet metal: where a point of the body went. amount: how much was done to it there.
vec3 crumple(vec3 p, int layer, int zones, float dice, out float amount) {
	amount = 0.0;
	if (zones == 0 || (lx_fleet > 0 && (layer == 3 || layer > 10))) return p;
	bool van = layer == 6 || layer == 10, cab = layer == 8;
	float hl = van ? 2.675 : layer == 7 ? 6.0 : cab ? 1.15 : 2.3, hw = van ? 1.0 : layer == 7 || cab ? 1.25 : 0.9, s = p.z / hw;
	float a = dent_noise(p * 2.3 + dice * 40.0), b = dent_noise(p * 5.1 + dice * 90.0);
	float f = mix(zone(zones, 0), zone(zones, 1), smoothstep(-0.8, 0.8, s)) * smoothstep(hl - 1.15, hl - 0.1, p.x) * (cab ? 0.35 : 1.0);
	float r = cab ? 0.0 : mix(zone(zones, 5), zone(zones, 4), smoothstep(-0.8, 0.8, s)) * smoothstep(hl - 1.0, hl - 0.1, -p.x);
	float along = smoothstep(-0.35 * hl, 0.35 * hl, p.x);
	float e = (s > 0.0 ? mix(zone(zones, 3), zone(zones, 2), along) : mix(zone(zones, 6), zone(zones, 7), along)) * smoothstep(0.5, 0.92, abs(s)) * (1.0 - 0.6 * smoothstep(0.95, 1.4, p.y));
	vec3 q = p;
	q.x += (r * (0.16 + 0.34 * a) - f * (0.2 + 0.42 * a));
	q.y += (f + r) * ((b - 0.42) * 0.17 + 0.1 * smoothstep(0.6, 0.8, p.y) * (1.0 - smoothstep(0.55, 1.0, max(f, r)) * 0.5)) * smoothstep(0.25, 0.6, p.y);
	q.z += (f + r) * (a - 0.5) * 0.2 - sign(s) * e * (0.03 + 0.24 * a * smoothstep(0.2, 0.55, p.y));
	q.y -= smoothstep(1.05, 1.4, p.y) * e * 0.08 * b;
	amount = min(1.0, max(max(f, r), e) * (0.55 + 0.7 * b));
	return q;
}
