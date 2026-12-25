// Letters painted on a wall some years ago: bone white, flaking, a run of rust from below.
shader_type canvas_item;
render_mode unshaded;
uniform float flicker = 1.0;
uniform float h = 60.0;            // height of the letters in pixels
uniform float t = 0.0;
uniform float use = 1.0;           // how much of it the years took
varying vec2 at;
float hash(vec2 p) { p = mod(p, 289.0); return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = at / h;
	float a = COLOR.a, fine = noise(p * vec2(60.0, 48.0)), big = noise(p * vec2(5.0, 7.0) + 3.0), run = noise(vec2(p.x * 38.0, p.y * 2.5));
	float worn = smoothstep(0.62, 0.7, fine * 0.55 + big * 0.5 + 0.06 * run);
	float scratch = smoothstep(0.03, 0.0, abs(fract(p.x * 0.9 + p.y * 0.55 + 0.2 * big) - 0.5) - 0.004) * step(0.45, fine);
	vec3 c = mix(vec3(0.93, 0.89, 0.81), vec3(0.72, 0.66, 0.58), smoothstep(0.3, 0.8, big));
	c = mix(c, vec3(0.62, 0.2, 0.11), smoothstep(0.55, 0.85, run) * 0.55);
	// Now and then the light behind it flickers.
	c *= 1.0 - 0.18 * flicker * step(0.985, hash(vec2(floor(t * 14.0), 5.0)));
	COLOR = vec4(c, a * (1.0 - 0.85 * use * max(worn, scratch * 0.8)));
}
