// Shapes of heads: fields that bend the one head we have, and in the same way what is worn on it, so that no hair ends up in a
// broad skull (tools/shape-heads.py: narrow, broad, round, long, soft, old). s: a shape, how much of it, another one, how much.
uniform highp sampler3D skulls : filter_linear, repeat_disable;
const vec3 SKULL_LOW = vec3(-0.14, -0.14, 0.0), SKULL_SIZE = vec3(0.28, 0.31, 0.112), SKULL_N = vec3(21.0, 23.0, 9.0);
const float SKULLS = 6.0;
// q: seen from the middle of the head, ahead, up, aside; m.
vec3 skull_at(vec3 q, vec4 s) {
	vec3 g = clamp((vec3(q.xy, abs(q.z)) - SKULL_LOW) / SKULL_SIZE, 0.0, 1.0) * (SKULL_N - 1.0) + 0.5;
	vec2 at = g.xy / SKULL_N.xy; float deep = SKULL_N.z * SKULLS;
	vec3 d = textureLod(skulls, vec3(at, (floor(s.x + 0.5) * SKULL_N.z + g.z) / deep), 0.0).xyz * s.y + textureLod(skulls, vec3(at, (floor(s.z + 0.5) * SKULL_N.z + g.z) / deep), 0.0).xyz * s.w;
	return vec3(d.xy, q.z < 0.0 ? -d.z : d.z);
}
void skull(vec3 q, vec4 s, inout vec3 p, inout vec3 n) {
	// 8 more: hair under a cap lies flat, or it would come out on top.
	if (s.x > 7.5) { s.x -= 8.0; p *= 1.0 - 0.17 * smoothstep(0.036, 0.062, q.y + 0.25 * q.x); }
	if (s.y == 0.0 && s.w == 0.0) return;
	const float STEP = 0.012;
	vec3 d = skull_at(q, s);
	n = normalize(n - vec3(dot(skull_at(q + vec3(STEP, 0.0, 0.0), s) - d, n), dot(skull_at(q + vec3(0.0, STEP, 0.0), s) - d, n), dot(skull_at(q + vec3(0.0, 0.0, STEP), s) - d, n)) / STEP);
	p += d;
}
