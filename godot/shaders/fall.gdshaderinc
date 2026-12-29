// Where the drops and flakes are (rain, snow). Each belongs to a lattice of cubes that never moves: it
// falls through the world, and the player walks through it. Which cube is drawn follows the view, where
// the drops are faded out. A view that widens does not stretch the cubes (that would drag every drop
// along); half of the drops change to a larger lattice while nobody sees them, then the other half.
uniform vec3 center;
uniform float level = 0.0;     // how wide the view is: 36 m x 1.5 ^ level
uniform vec2 drift;            // m the wind has carried them so far
uniform float fell = 0.0;      // m they have fallen so far
uniform float fine = 1.0;      // below 1: smaller, lower cubes, for the many that show in the light of lamps only
// s: seed 0..1, pace: how fast this one is, side: m of its cube, share: how much of it is seen.
vec3 falling(vec3 s, float pace, vec2 sway, out float share) {
	float o = floor(level), side;
	if (mod(o, 2.0) != step(0.5, fract(s.y * 37.3))) o += 1.0;
	side = 36.0 * pow(1.5, o + 1.0) * fine;
	float tall = side * (fine < 1.0 ? 0.3 : 0.7), low = center.y - tall * (fine < 1.0 ? 0.05 : 0.15);
	vec3 p;
	p.xz = center.xz + mod(s.xz * side + drift + sway - center.xz, vec2(side)) - side * 0.5;
	p.y = low + mod(s.y * tall - fell * pace - low, tall);
	vec2 e = abs(p.xz - center.xz) / side;
	float up = (p.y - low) / tall;
	share = min(1.0, 1.6 * (1.0 - abs(level - o))) * (1.0 - smoothstep(0.32, 0.5, max(e.x, e.y))) * (1.0 - smoothstep(0.85, 1.0, up)) * smoothstep(0.0, 0.05, up);
	return p;
}
