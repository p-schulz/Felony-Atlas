// What a plant and the ink line around it have in common (plant.gdshader, outline_plant.gdshader).
uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 season = vec4(0.0);           // blossom, young leaves, autumn, bare
uniform vec4 you = vec4(0.0);              // the player (w: how wide a crown opens above them)

// The wind: whole trees lean a little, twigs flutter. p: the point in the world, c: COLOR, number: of the tree.
vec3 swayed(vec3 p, vec4 c, vec2 uv, float number, float rain, float time) {
	float w = (0.35 + 0.65 * rain) * c.a, f = 6.28 * number;
	vec3 s = vec3(sin(time * 0.9 + p.x * 0.05 + f), 0.0, cos(time * 0.7 + p.z * 0.05 + f)) * 0.10 * w;
	if (c.b < 0.9) s += vec3(sin(time * 2.7 + 40.0 * c.r), 0.5 * sin(time * 3.4 + 70.0 * c.r), cos(time * 2.3 + 55.0 * c.r)) * 0.035 * (0.5 + rain) * (fract(uv.y * 3.0) > 0.98 ? 0.2 : 1.0);
	return s;
}
// The crown opens where it would hide the player. at: the point, p: the player, both for the camera.
bool opened(vec3 at, vec3 p, vec2 px) {
	float s = dot(at, p) / dot(p, p), d = length(at - p * s) / max(s, 0.05);
	if (s >= 0.985) return false;
	float open = 1.0 - smoothstep(you.w * 0.55, you.w, d);
	int a = int(px.x) & 3, b = int(px.y) & 3, x = a ^ b;
	float grid = (float(((x & 1) << 3) | ((b & 1) << 2) | (x & 2) | ((b & 2) >> 1)) + 0.5) / 16.0;
	return grid < open * 0.88;
}
