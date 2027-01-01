// The city in ink, as on the comic pages (Options > Graphics > Ink look): black, two tones, light, and
// red, the only colour that stays. Works on the finished picture. The edge between two tones wavers and
// is drawn anew a few times a second; the strokes in the half tone lie on the ground, not on the glass.
uniform float ink = 0.0;           // how much of it
uniform float ink_beat = 0.0;      // counts the drawings
uniform float ink_dark = 1.0;      // where black begins: more, more of it
uniform float ink_mid = 1.0;       // where shade ends: more, more of it
uniform float ink_light = 1.0;     // where light begins: more, less of it
uniform float ink_half = 1.0;      // a step in the middle of every tone
uniform float ink_lift = 0.0;      // how much lighter than black black is
uniform float ink_red = 1.0;       // how easily something counts as red; 0: nothing does
uniform float ink_brightness = 1.0; uniform float ink_contrast = 1.0; uniform float ink_saturation = 1.0;      // of the drawing, before those of the whole picture
uniform vec3 ink_tint[3];          // shade, half tone and light, by day (Main.INKS)
uniform vec3 ink_accent[3];        // the same for what is red (Main.ACCENTS)
uniform float ink_hatch = 1.0;
uniform float ink_wobble = 1.0;
uniform float ink_hue = 0.35;      // how much is left of the other colours
uniform float ink_px = 1.0;        // pixels to a point of the interface
uniform vec3 eye;                  // the camera, over the ground under what it looks at; x and z within 1024 m
uniform vec3 ray_00; uniform vec3 ray_10; uniform vec3 ray_01; uniform vec3 ray_11;      // to the corners of the picture
// How a pixel of the picture is read.
#ifndef INK_TAP
#define INK_TAP(s, p) textureLod(s, p, 0.0).rgb
#endif
const vec3 INK_W = vec3(0.30, 0.59, 0.11);

float ink_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ink_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ink_hash(i), ink_hash(i + vec2(1.0, 0.0)), f.x), mix(ink_hash(i + vec2(0.0, 1.0)), ink_hash(i + vec2(1.0)), f.x), f.y);
}
// The strokes of a face (person.gdshader) come in three colours nothing else has. x: a line, y: a faint one, z: teeth.
vec3 ink_sign(vec3 c) {
	vec2 low = vec2(min(c.r, c.b), min(c.g, c.b)), top = vec2(max(c.r, c.b), max(c.g, c.b)), other = vec2(c.g, c.r);
	return vec3(step(vec2(0.22), low) * step(top, low * 1.22) * step(other, low * 0.22), step(0.16, c.g) * step(0.33 * c.g, c.b) * step(c.b, 0.78 * c.g) * step(c.r, 0.25 * c.g));
}
// Near one, in a mix with what is beside it.
float ink_stain(vec3 c) { return step(0.10, max(c.r, c.b)) * max(step(c.g, 0.72 * min(c.r, c.b)) * step(0.5 * c.r, c.b), step(c.r, 0.72 * min(c.g, c.b)) * max(step(abs(c.g - c.b), 0.15 * c.g), step(c.r, 0.4 * c.g) * step(0.3 * c.g, c.b))); }
// Planes instead of grain: of the four corners around a pixel the calm ones count.
vec3 ink_calm(sampler2D s, vec2 uv, vec2 px, out float stains) {
	stains = 0.0; float hit = 0.0;
	vec3 sum = vec3(0.0); float all_ = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 c = vec2(float(i & 1) * 2.0 - 1.0, float(i >> 1) * 2.0 - 1.0) * px;
		vec3 a = INK_TAP(s, uv + c * vec2(0.4, 0.4)), b = INK_TAP(s, uv + c * vec2(2.2, 0.7)),
			d = INK_TAP(s, uv + c * vec2(0.7, 2.2)), e = INK_TAP(s, uv + c * vec2(2.0, 2.0));
		// Lines of a face, and what they ran into, count for nothing as long as there is something beside them.
		vec4 k = vec4(ink_stain(a), ink_stain(b), ink_stain(d), ink_stain(e)), g = 1.0 - 0.98 * k;
		vec3 m = (a * g.x + b * g.y + d * g.z + e * g.w) / dot(g, vec4(1.0));
		float v = dot(abs(a - m) * g.x + abs(b - m) * g.y + abs(d - m) * g.z + abs(e - m) * g.w, vec3(1.0));
		vec3 q = ink_sign(a) + ink_sign(b) + ink_sign(d) + ink_sign(e);
		hit += q.x + q.y + q.z; k.x = dot(k, vec4(1.0)); stains += k.x;
		v = (0.02 + dot(g, vec4(1.0))) / (0.0004 + v * v * v); sum += m * v; all_ += v;
	}
	stains *= step(0.5, hit);        // violet clothes are violet
	return sum / all_;
}
// Parallel strokes; full: how much of the paper they cover.
float ink_strokes(float y, float full, float w) {
	float d = abs(fract(y) - 0.5) * 2.0;
	return smoothstep(1.0 - full - w, 1.0 - full + w, d) * clamp(full / w, 0.0, 1.0);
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
	float stains; vec3 c = ink_calm(s, uv + shift * px, px, stains);
	if (stains > 0.5) c.b = min(c.b, c.g);                 // and what is left of them is no colour of the skin
	vec3 sign_ = ink_sign(INK_TAP(s, uv));
	float l = dot(c, INK_W), top = max(c.r, max(c.g, c.b)), low = min(c.r, min(c.g, c.b));
	float red = step(0.001, ink_red) * smoothstep(0.42, 0.60, ink_red * (c.r - max(c.g, c.b) - 1.2 * max(c.g - c.b, 0.0)) / max(top, 0.04)) * smoothstep(0.10, 0.20, top);
	red *= 1.0 - step(0.5, stains);
	l = mix(l, top * 0.62, red) + n * 0.035 * ink_wobble;
	// By night there is less light to share out.
	float a = mix(0.17, 0.085, night_) * ink_dark, b = max(mix(0.40, 0.25, night_) * ink_mid, a + 0.03), d = max(mix(0.68, 0.60, night_) * ink_light, b + 0.03), w = clamp(fwidth(l) * 0.8, 0.008, 0.06);
	float t1 = smoothstep(a - w, a + w, l), t2 = smoothstep(b - w, b + w, l), t3 = smoothstep(d - w, d + w, l);
	vec3 k0 = vec3(0.027, 0.024, 0.039), k1 = ink_tint[0] * mix(vec3(1.0), vec3(0.60, 0.632, 0.811), night_), k2 = ink_tint[1] * mix(vec3(1.0), vec3(0.679, 0.699, 0.842), night_), k3 = ink_tint[2];
	float warm = clamp((c.r - c.b) * 2.6, 0.0, 1.0) * mix(0.35, 1.0, night_);
	k2 = mix(k2, k2 * vec3(1.30, 1.02, 0.66), warm); k3 = mix(k3, vec3(0.93, 0.76, 0.47), warm);
	vec3 hue = c / max(l, 0.02); hue = clamp(mix(vec3(1.0), hue, ink_hue), 0.5, 1.6);
	k1 *= mix(vec3(1.0), hue, 0.8); k2 *= hue;
	// Where much is left of the colours, strong ones stay in the light as well: an orange jacket is no bare skin.
	k3 *= mix(vec3(1.0), hue, smoothstep(0.35, 0.70, ink_hue) * smoothstep(0.35, 0.60, (top - low) / max(top, 0.04)));
	k1 = mix(k1, ink_accent[0], red); k2 = mix(k2, ink_accent[1], red); k3 = mix(k3, ink_accent[2], red);
	k0 = mix(k0, k1, 0.8 * ink_lift);
	// What shares a tone and is not the same is still told apart: the lighter half of it goes a step toward the next.
	// Red is one ink.
	// A wash, not a line: its edge is soft, else every stain on a wall gets one.
	vec3 hm = vec3(a * 0.55, mix(a, b, 0.5), mix(b, d, 0.45)), hw = vec3(0.35, 0.22, 0.22) * vec3(a, b - a, d - b);
	vec3 h = smoothstep(hm - hw, hm + hw, vec3(l)) * ink_half * (1.0 - red);
	vec3 paper = mix(k1, k2, 0.26 * h.y);
	// Strokes where the half tone runs into black. Twice as many of them each time the ground is half as far away.
	float step_ = log2(max(far, 4.0) * 0.024 * ink_px * inversesqrt(clamp(-normalize(ray).y, 0.05, 1.0))), o = floor(step_), size = exp2(o) * 0.42, next = step_ - o;
	vec2 q = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83)) * g / size;
	float deep = 1.0 - smoothstep(a, mix(a, b, 0.75), l), full = deep * 0.62 * ink_hatch * (1.0 - red);
	// On the way there every other stroke gets thinner until it is gone, and the rest thicker until they are the only
	// ones: they lie on each other, and waver alike, so that nothing jumps where one size becomes the next.
	float y = q.y + 0.10 * mix(ink_noise(q * vec2(0.35, 1.0)), 2.0 * ink_noise(q * vec2(0.175, 0.5)), next);
	float line = max(ink_strokes(y, full * (1.0 - next), 0.16), ink_strokes(y * 0.5, full * mix(0.5, 1.0, next), mix(0.08, 0.16, next)));
	line *= 1.0 - smoothstep(250.0, 600.0, far);
	vec3 o3 = mix(mix(k0, k1, 0.30 * h.x), mix(paper, k0, line), t1);
	o3 = mix(o3, mix(k2, k3, 0.24 * h.z), t2); o3 = mix(o3, k3, t3);
	// Nor does the edge of a face waver: it is a few pixels.
	o3 = mix(o3, k0, mix(0.85, 0.60, smoothstep(0.12, 0.45, dot(o3, INK_W))) * sign_.x + 0.26 * sign_.y);          // pencil, not ink
	o3 = mix(o3, ink_tint[2] * mix(1.0, 0.85, night_), sign_.z);
	o3 = pow(max(o3, 0.0), vec3(1.0 / ink_brightness));
	o3 = clamp((o3 - 0.42) * ink_contrast + 0.42, 0.0, 1.0);
	return clamp(mix(vec3(dot(o3, INK_W)), o3, ink_saturation), 0.0, 1.0);
}
