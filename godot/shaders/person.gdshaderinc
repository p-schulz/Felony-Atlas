// People: one skin that follows 31 bones. OsmAgentView (core/src/view/agent_view.cpp) writes a row of the
// texture `people` per person: three texels per bone (a 3 x 4 matrix), then what they look like.
// INSTANCE_CUSTOM.x is the row. The meshes come from tools/build-people.py: CUSTOM0 the bones
// and the kind (0 body, 1 skirt or tails, 2 head, 3 hand), UV how much of the second and third, UV2.x corners in the shade, UV2.y finger nails.
#include "skull.gdshaderinc"
uniform sampler2D people : filter_nearest, repeat_disable;
const int LOOKS = 93;
const float SHOULDER = 1.425;
const vec3 HIP = vec3(0.925, 0.495, 0.092);      // how high the hip and the knee are, how far aside
const int THIGHS[2] = { 12, 24 };
vec4 look_up(int at, int row) { return texelFetch(people, ivec2(at, row), 0); }
float hump(float x, float w) { return exp(-x * x / (w * w)); }

// p, n: the point and its normal in the pose of the mesh; become those of this person. arm: how far it belongs to an arm.
// Whoever attacks shows the teeth: the brows of Skeleton (pose in core/src/world/ragdoll.cpp) go that low for nothing else.
float snarl(vec4 says) { return smoothstep(-0.62, -0.74, says.z); }
void embody(inout vec3 p, inout vec3 n, vec4 bones, vec2 uv, int row, out float arm) {
	ivec4 b = ivec4(round(bones * 255.0));
	vec3 w = vec3(1.0 - uv.x - uv.y, uv);
	vec3 trunk = w * vec3(b.x < 3 || b.x == 28, b.y < 3 || b.y == 28, b.z < 3 || b.z == 28);
	float t = trunk.x + trunk.y + trunk.z;
	bvec3 is_arm = bvec3((b.x >= 4 && b.x < 12) || (b.x >= 16 && b.x < 24) || b.x > 28, (b.y >= 4 && b.y < 12) || (b.y >= 16 && b.y < 24) || b.y > 28, (b.z >= 4 && b.z < 12) || (b.z >= 16 && b.z < 24) || b.z > 28);
	arm = dot(w, vec3(is_arm));
	if (b.w == 2) {
		// A woman's face: a small pointed chin, a narrow jaw, soft cheekbones and brows, less nose, a slim neck.
		float s = look_up(LOOKS + 7, row).y;
		vec3 q = p - vec3(0.03, 1.63, 0.0);
		float ahead = smoothstep(0.0, 0.05, q.x), low = smoothstep(-0.005, -0.085, q.y), jaw = low * smoothstep(-0.135, -0.10, q.y);
		vec4 made = look_up(LOOKS + 11, row), says = look_up(LOOKS + 12, row);
		// Teeth together, lips apart, as wide as they go.
		float grim = snarl(says);
		says.x = mix(says.x, 0.78, grim); says.y = mix(says.y, 0.6, grim);
		float stout = min(look_up(LOOKS + 7, row).x, 1.6);
		// Everyone's own: how wide below, the nose, how long, how full the cheeks.
		float nose = hump(q.z, 0.013) * smoothstep(0.075, 0.095, q.x) * hump(q.y + 0.020, 0.024), below = smoothstep(0.0, -0.10, q.y) * smoothstep(-0.135, -0.105, q.y), mouth = hump(q.y + 0.0655, 0.011) * ahead;
		p.z *= 1.0 + 0.055 * made.x * jaw + 0.030 * stout * low * smoothstep(-0.14, -0.10, q.y) + 0.020 * made.w * hump(q.y + 0.03, 0.03);
		p.x += nose * (0.0045 * made.y) + 0.0035 * stout * ahead * hump(q.y + 0.095, 0.02); p.z *= 1.0 + 0.16 * made.y * nose;
		p.y += 0.0045 * made.z * below;
		// What the face says. The jaw turns about the ears; corners of the mouth, brows.
		// It opens along the line between the lips, which sags in the middle, and not at the corners.
		float apart = mix(0.12 + 0.88 * sqrt(max(1.0 - q.z * q.z / (0.0225 * 0.0225), 0.0)), 1.0, smoothstep(-0.071, -0.088, q.y));
		apart = mix(apart, 1.0, 0.9 * grim * smoothstep(0.025, 0.020, abs(q.z)));
		float chin = apart * smoothstep(-0.0645, -0.0685, q.y + 0.0017 - 6.9 * min(q.z * q.z, 0.0006)) * smoothstep(-0.02, 0.05, q.x) * smoothstep(-0.140, -0.105, q.y) * (1.0 - 0.75 * smoothstep(0.016, 0.034, abs(q.z)) * step(-0.080, q.y));
		p.y -= says.x * 0.0150 * chin; p.x -= says.x * 0.0050 * chin;
		float corner = hump(abs(q.z) - 0.023, 0.009) * mouth;
		p.y += says.y * 0.0042 * corner + 0.0014 * says.y * hump(abs(q.z) - 0.036, 0.016) * hump(q.y + 0.028, 0.016) * ahead; p.z += sign(q.z) * (0.0020 * max(says.y, 0.0) - 0.0022 * says.x) * corner;
		p.y += hump(q.y - 0.0285, 0.0085) * ahead * (0.0034 * max(says.z, 0.0) - 0.0030 * max(-says.z, 0.0) * hump(abs(q.z) - 0.010, 0.017));
		p.z *= 1.0 - s * (0.22 * jaw * (0.45 + 0.55 * ahead) + 0.07 * hump(q.y + 0.022, 0.024) + 0.13 * smoothstep(-0.095, -0.13, q.y));
		// Not at the throat: the neck of the body would stick out of it.
		float above = smoothstep(-0.122, -0.104, q.y);
		p.y += s * 0.013 * ahead * smoothstep(-0.045, -0.10, q.y) * above;
		p.x -= s * ahead * (0.007 * smoothstep(-0.075, -0.10, q.y) * above + 0.006 * hump(q.y - 0.030, 0.013) + 0.007 * hump(abs(q.z) - 0.043, 0.018) * hump(q.y + 0.022, 0.022) + 0.007 * hump(q.y + 0.022, 0.022) * hump(q.z, 0.013));
		skull(q, look_up(LOOKS + 14, row), p, n);
	}
	// The roll of a turtleneck.
	if (b.w == 2 && look_up(LOOKS + 13, row).w > 1.5) p += n * 0.0050 * smoothstep(-0.104, -0.112, p.y - 1.63 + 0.55 * max(p.x - 0.045, 0.0));
	// Skirts and tails of another time are longer, and swing wider for it.
	if (b.w == 1) { float more = look_up(LOOKS + 12, row).w, below = max(0.95 - p.y, 0.0); p.y -= more * below; p.xz *= 1.0 + 0.5 * more * below; }
	if (b.w < 2) {
		// Build: fat, woman, how much narrower the shoulders are, muscles; how thick the clothes are.
		vec4 s = look_up(LOOKS + 7, row), c = look_up(LOOKS + 8, row), k = look_up(LOOKS + 6, row);
		float side = sign(p.z), out_ = abs(p.z), front = smoothstep(-0.02, 0.06, p.x);
		p += n * t * s.x * (0.042 * hump(p.y - 1.08, 0.17) * (0.45 + 0.75 * front) + 0.012);
		p.z *= 1.0 + t * s.y * (0.05 * hump(p.y - 0.93, 0.09) - 0.10 * hump(p.y - 1.12, 0.10));
		p.x += t * s.y * front * 0.034 * hump(p.y - 1.315, 0.055) * hump(out_ - 0.068, 0.052);
		p.x -= t * (1.0 - s.y) * front * 0.017 * hump(p.y - 1.31, 0.05) * hump(out_ - 0.075, 0.05);
		p.x -= t * s.y * (1.0 - front) * 0.016 * hump(p.y - 0.93, 0.08);
		p.z *= 1.0 - t * s.y * 0.13 * smoothstep(1.46, 1.52, p.y);
		p.z -= side * s.z * t * smoothstep(0.04, 0.19, out_) * smoothstep(1.2, 1.36, p.y);
		p += n * s.w * (0.010 * arm + 0.007 * t * smoothstep(1.2, 1.35, p.y));
		if (b.w == 0) {
			// The end of the neck stays inside that of the head, also when the head bends.
			float end = smoothstep(1.492, 1.520, p.y) * t; p.x = mix(p.x, -0.030, 0.42 * end); p.z *= 1.0 - 0.30 * end;
			float reach = dot(vec2(out_ - 0.19, p.y - SHOULDER), vec2(0.643, -0.766));
			float leg = (1.0 - arm) * (1.0 - smoothstep(k.y - 0.012, k.y + 0.004, p.y)) * smoothstep(k.x - 0.004, k.x + 0.01, p.y) * step(0.1, p.y);
			float shirt = (1.0 - arm) * smoothstep(k.y - 0.008, k.y + 0.010, p.y) * smoothstep(1.51, 1.47, p.y) + arm * step(reach, look_up(LOOKS + 3, row).w - 0.004);
			p += n * (c.x * shirt + c.y * leg * (0.35 + 0.65 * smoothstep(0.55, 0.12, p.y) + 0.35 * hump(p.y - 0.93, 0.1)));
		} else p += n * s.x * 0.03;
	}
	vec4 r[3];
	for (int i = 0; i < 3; i++) {
		r[i] = look_up(b.x * 3 + i, row) * w.x;
		if (w.y > 0.0) r[i] += look_up(b.y * 3 + i, row) * w.y;
		if (w.z > 0.0) r[i] += look_up(b.z * 3 + i, row) * w.z;
	}
	p = vec3(dot(r[0], vec4(p, 1.0)), dot(r[1], vec4(p, 1.0)), dot(r[2], vec4(p, 1.0)));
	n = vec3(dot(r[0].xyz, n), dot(r[1].xyz, n), dot(r[2].xyz, n));
	n /= max(length(n), 1e-6);
	if (b.w == 1) {
		// A skirt or tails lie over a raised thigh, not in it.
		for (int s = 0; s < 2; s++) {
			vec4 h = vec4(0.0, HIP.x, s == 0 ? -HIP.z : HIP.z, 1.0), k = vec4(0.0, HIP.y, h.z, 1.0), m0 = look_up(THIGHS[s] * 3, row), m1 = look_up(THIGHS[s] * 3 + 1, row), m2 = look_up(THIGHS[s] * 3 + 2, row);
			vec3 from = vec3(dot(m0, h), dot(m1, h), dot(m2, h)), to = vec3(dot(m0, k), dot(m1, k), dot(m2, k)), way = to - from;
			float at = dot(p - from, way) / max(dot(way, way), 1e-6), size = length(way) / (HIP.x - HIP.y), r = mix(0.106, 0.092, clamp(at, 0.0, 1.0)) * size;
			vec3 d = p - from - way * clamp(at, 0.0, 1.05);
			float out_ = dot(d, n), aside = length(d - n * out_);
			p += n * clamp(sqrt(max(r * r - aside * aside, 0.0)) - out_, 0.0, 0.22 * size) * (1.0 - smoothstep(r, r * 1.7, aside)) * smoothstep(0.05, 0.3, at) * smoothstep(1.45, 1.2, at);
		}
	}
}
