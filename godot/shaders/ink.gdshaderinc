// The city in ink, as on the comic pages (Options > Graphics > Ink look): black, two tones, light, and
// red, the only colour that stays. Works on the finished picture. The edge between two tones wavers and
// is drawn anew a few times a second; the strokes in the half tone lie on the ground, not on the glass.
uniform float ink = 0.0;           // how much of it
uniform float ink_beat = 0.0;      // counts the drawings
uniform float ink_dark = 1.0;      // where black begins: more, more of it
uniform float ink_hatch = 1.0;
uniform float ink_wobble = 1.0;
uniform float ink_hue = 0.35;      // how much is left of the other colours
uniform float ink_px = 1.0;        // pixels to a point of the interface
uniform vec3 eye;                  // the camera, over the ground under what it looks at; x and z within 1024 m
uniform vec3 ray_00; uniform vec3 ray_10; uniform vec3 ray_01; uniform vec3 ray_11;      // to the corners of the picture
const vec3 INK_W = vec3(0.30, 0.59, 0.11);

float ink_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ink_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ink_hash(i), ink_hash(i + vec2(1.0, 0.0)), f.x), mix(ink_hash(i + vec2(0.0, 1.0)), ink_hash(i + vec2(1.0)), f.x), f.y);
}
// Planes instead of grain: of the four corners around a pixel the calm ones count.
vec3 ink_calm(sampler2D s, vec2 uv, vec2 px) {
	vec3 sum = vec3(0.0); float all_ = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 c = vec2(float(i & 1) * 2.0 - 1.0, float(i >> 1) * 2.0 - 1.0) * px;
		vec3 a = textureLod(s, uv + c * vec2(0.4, 0.4), 0.0).rgb, b = textureLod(s, uv + c * vec2(2.2, 0.7), 0.0).rgb,
			d = textureLod(s, uv + c * vec2(0.7, 2.2), 0.0).rgb, e = textureLod(s, uv + c * vec2(2.0, 2.0), 0.0).rgb;
		vec3 m = (a + b + d + e) * 0.25;
		float v = dot(abs(a - m) + abs(b - m) + abs(d - m) + abs(e - m), vec3(1.0));
		v = 1.0 / (0.0004 + v * v * v); sum += m * v; all_ += v;
	}
	return sum / all_;
}
// Parallel strokes; full: how much of the paper they cover.
float ink_strokes(vec2 q, float full, float w) {
	float d = abs(fract(q.y + 0.10 * ink_noise(q * vec2(0.35, 1.0))) - 0.5) * 2.0;
	return smoothstep(1.0 - full - w, 1.0 - full + w, d) * step(0.001, full);
}
vec3 inked(sampler2D s, vec2 uv, vec2 pixel, float night_) {
	vec2 px = pixel * ink_px, at = uv / px;
	// Where on the ground this pixel looks, and how much of it a pixel covers.
	vec3 ray = mix(mix(ray_00, ray_10, uv.x), mix(ray_01, ray_11, uv.x), uv.y);
	float far = ray.y < -0.02 ? min(eye.y / -ray.y, 4000.0) : 4000.0;
	vec2 g = eye.xz + ray.xz * far;
	float jump = fract(ink_beat * 0.6180) * 61.0;
	float n = ink_noise(at / 34.0 + jump) * 0.6 + ink_noise(at / 13.0 - jump) * 0.4 - 0.5;
	vec2 shift = (vec2(ink_noise(at / 22.0 + jump), ink_noise(at / 22.0 + 40.0 - jump)) - 0.5) * 2.2 * ink_wobble;
	vec3 c = ink_calm(s, uv + shift * px, px);
	float l = dot(c, INK_W), top = max(c.r, max(c.g, c.b)), low = min(c.r, min(c.g, c.b));
	float red = smoothstep(0.42, 0.60, (c.r - max(c.g, c.b) - 1.2 * max(c.g - c.b, 0.0)) / max(top, 0.04)) * smoothstep(0.10, 0.20, top);
	l = mix(l, top * 0.62, red) + n * 0.035 * ink_wobble;
	// By night there is less light to share out.
	float a = mix(0.17, 0.085, night_) * ink_dark, b = mix(0.40, 0.25, night_), d = mix(0.68, 0.60, night_), w = clamp(fwidth(l) * 0.8, 0.008, 0.06);
	float t1 = smoothstep(a - w, a + w, l), t2 = smoothstep(b - w, b + w, l), t3 = smoothstep(d - w, d + w, l);
	vec3 k0 = vec3(0.027, 0.024, 0.039), k1 = mix(vec3(0.225, 0.19, 0.265), vec3(0.135, 0.12, 0.215), night_), k2 = mix(vec3(0.53, 0.465, 0.475), vec3(0.36, 0.325, 0.40), night_), k3 = vec3(0.95, 0.915, 0.847);
	float warm = clamp((c.r - c.b) * 2.6, 0.0, 1.0) * mix(0.35, 1.0, night_);
	k2 = mix(k2, k2 * vec3(1.30, 1.02, 0.66), warm); k3 = mix(k3, vec3(0.93, 0.76, 0.47), warm);
	vec3 hue = c / max(l, 0.02); hue = clamp(mix(vec3(1.0), hue, ink_hue), 0.5, 1.6);
	k1 *= mix(vec3(1.0), hue, 0.8); k2 *= hue;
	vec3 r1 = vec3(0.40, 0.05, 0.05), r2 = vec3(0.784, 0.094, 0.078), r3 = vec3(0.95, 0.36, 0.20);
	k1 = mix(k1, r1, red); k2 = mix(k2, r2, red); k3 = mix(k3, r3, red);
	// Strokes where the half tone runs into black. Twice as many of them each time the ground is half as far away.
	float step_ = log2(max(far, 4.0) * 0.024 * ink_px * inversesqrt(clamp(-normalize(ray).y, 0.05, 1.0))), o = floor(step_), size = exp2(o) * 0.42, next = step_ - o;
	vec2 q = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * g / size;
	float deep = 1.0 - smoothstep(a, mix(a, b, 0.75), l), full = deep * 0.62 * ink_hatch * (1.0 - red);
	float line = ink_strokes(q, full * (1.0 - next), 0.16);
	line = max(line, ink_strokes(q * 0.5 + 0.25, full * max(next, 0.6), 0.10));
	line *= 1.0 - smoothstep(250.0, 600.0, far);
	vec3 o3 = mix(k0, mix(k1, k0, line), t1);
	o3 = mix(o3, k2, t2); o3 = mix(o3, k3, t3);
	return o3;
}
