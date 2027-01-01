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

// The garage of a safe house while its door is open (scripts/game/garages.gd): a doorway, and a room behind it.
global uniform vec4 lx_bay;        // the middle of the doorway at the floor, and how high it is
global uniform vec4 lx_bay_to;     // the way in (x, z), half the width of the door (0: none), how deep the room is
// out: how far in front of the wall it takes things away too.
bool bay_away(vec3 p, float out_) {
	if (lx_bay_to.z <= 0.0) return false;
	vec3 d = p - lx_bay.xyz;
	float t = dot(d.xz, lx_bay_to.xy), s = abs(d.x * lx_bay_to.y - d.z * lx_bay_to.x), k = lx_bay.w / 2.6, more = step(0.35 * k, t);
	return t > -out_ && t < lx_bay_to.w && s < lx_bay_to.z + 0.7 * k * more && d.y > 0.0 && d.y < lx_bay.w + 0.35 * k * max(more, step(0.3, out_));
}
