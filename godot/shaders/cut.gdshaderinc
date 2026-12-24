// While the player is in a road tunnel the city above it is cut open, in a round window.
global uniform vec4 lx_cut;        // the player, and how wide (m, 0: closed)
global uniform vec3 lx_eye;        // the camera (not the one of a shadow)

// lift: how high above the player's floor things stay whole.
bool cut_away(vec3 p, vec2 px, float lift) {
	if (lx_cut.w <= 0.0 || p.y < lx_cut.y + lift + 0.05 * distance(p.xz, lx_cut.xz)) return false;
	vec2 q = lx_eye.xz + (p.xz - lx_eye.xz) * (lx_eye.y - lx_cut.y) / max(lx_eye.y - p.y, 0.1);
	return distance(q, lx_cut.xz) < lx_cut.w - 1.2 * fract(sin(dot(floor(px), vec2(12.9898, 78.233))) * 43758.5453);
}
