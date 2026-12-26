// The front doors by layer, as DOORS in core/src/view/shapes.cpp: x from, to, height from, to; belt, how the front edge leans.
const vec4 DOOR[15] = { vec4(-0.01, 0.98, 0.30, 1.35), vec4(0.02, 1.04, 0.30, 1.37), vec4(-0.01, 0.98, 0.30, 1.37), vec4(-0.01, 1.0, 0.52, 1.56), vec4(-0.66, 0.86, 0.28, 1.20),
	vec4(-0.01, 0.98, 0.30, 1.35), vec4(0.01, 1.02, 0.42, 1.92), vec4(4.95, -0.2, 0.40, 2.62), vec4(-0.35, 0.95, 1.12, 2.62), vec4(1.1, -2.9, 0.42, 2.60),
	vec4(0.01, 1.02, 0.42, 1.92), vec4(0.0, 0.92, 0.34, 1.36), vec4(0.0, 0.92, 0.34, 1.36), vec4(-0.62, 0.62, 0.32, 1.22), vec4(-0.6, 1.0, 0.34, 1.35) };
const vec2 RAKE[15] = { vec2(0.93, 1.45), vec2(0.93, 1.5), vec2(0.93, 1.45), vec2(1.12, 1.35), vec2(0.90, 1.9), vec2(0.93, 1.45), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0), vec2(3.0, 0.0),
	vec2(3.0, 0.0), vec2(0.95, 1.3), vec2(0.95, 1.3), vec2(0.90, 1.6), vec2(0.93, 1.4) };
bool not_here(vec3 p, int layer, int code) {
	vec4 d = DOOR[layer];
	if (code >= 10) {
		bool right = code >= 40;
		float w = (layer == 7 ? 0.6 : 0.65) * float(code - (right ? 40 : 10)) / 20.0;
		return p.z * (right ? 1.0 : -1.0) > 0.7 && p.y > d.z && p.y < d.w && (abs(p.x - d.x) < w || abs(p.x - d.y) < w);
	}
	bool right = code == 2 || code == 4;
	bool door = p.z * (right ? 1.0 : -1.0) > 0.4 && p.x > d.x && p.x < d.y - max(0.0, p.y - RAKE[layer].x) * RAKE[layer].y && p.y > d.z && p.y < d.w;
	return door == (code < 3);
}
// How it rides on the indicator, see AgentView::vehicle.
int door_code(float w) { return int(floor((w + 2.0) / 4.0)); }
