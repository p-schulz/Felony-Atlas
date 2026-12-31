// While the player is in a road tunnel the city above it is cut open, in a round window.
global uniform vec4 lx_cut;        // the player, and how wide (m, 0: closed)
global uniform vec3 lx_eye;        // the camera (not the one of a shadow)

// lift: how high above the player's floor things stay whole.
bool cut_away(vec3 p, vec2 px, float lift) {
	if (lx_cut.w <= 0.0 || p.y < lx_cut.y + lift + 0.05 * distance(p.xz, lx_cut.xz)) return false;
	vec2 q = lx_eye.xz + (p.xz - lx_eye.xz) * (lx_eye.y - lx_cut.y) / max(lx_eye.y - p.y, 0.1);
	return distance(q, lx_cut.xz) < lx_cut.w - 1.2 * fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
}

// Where a house, a roof or a bridge hides the player it opens around them (scripts/game/peek.gd).
global uniform vec4 lx_peek;       // the player's chest, and how wide (m, 0: closed)

// How far off the line from the camera to the player a point is, in widths of the window; 9: behind them, or lower than `lift` above the chest.
float peek_off(vec3 p, float lift) {
	if (lx_peek.w <= 0.0 || p.y < lx_peek.y + lift) return 9.0;
	vec3 d = lx_peek.xyz - lx_eye, q = p - lx_eye;
	float far = length(d), t = dot(q, d) / (far * far);
	if (t < 0.0 || t * far > far - 0.45) return 9.0;
	return length(q - d * t) / max(t, 0.05) / lx_peek.w;
}
bool peek_away(vec3 p, vec2 px, float lift) {
	float off = peek_off(p, lift);
	return off < 1.0 && fract(52.9829189 * fract(dot(floor(px), vec2(0.06711056, 0.00583715)))) > smoothstep(0.95, 1.0, off);
}
