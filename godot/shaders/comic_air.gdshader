// What moves in front of a painted panel: rain, paper grain, smoke. The colour says which:
// red: how much rain, blue: how much grain, at a place in units of the page's height; green: a column of smoke
// that rises from the middle of the lower edge.
shader_type canvas_item;
render_mode unshaded;
uniform float now = 0.0;       // s, in the steps in which everything moves (ComicPages)
uniform float beat = 0.0;      // number of the step: new grain every time
uniform float fall = 1.0;      // speed of the rain
uniform float grain = 1.0;
varying vec4 what;
void vertex() { what = COLOR; }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	if (what.g > 0.5) {
		float y = 1.0 - UV.y;
		float sway = (sin(y * 6.0 - now * 0.8) * 0.10 + sin(y * 15.0 - now * 1.5) * 0.03) * y;
		float n = noise(vec2(UV.x * 6.0, UV.y * 5.0 + now * 0.5)) * 0.65 + noise(vec2(UV.x * 14.0, UV.y * 11.0 + now * 0.9)) * 0.35;
		float d = abs(UV.x - 0.5 - sway) / (0.02 + 0.30 * y * sqrt(y));
		COLOR = vec4(0.93, 0.87, 0.81, smoothstep(1.0, 0.1, d) * pow(1.0 - y, 1.3) * smoothstep(0.0, 0.04, y) * (0.15 + n) * 0.62 * what.a);
	} else {
		float a = 0.0;
		for (int i = 0; i < 2; i++) {
			float k = i == 0 ? 1.0 : 1.7;
			vec2 p = vec2((UV.x + UV.y * 0.22) * 34.0 * k, UV.y * 1.7 * k);
			float c = floor(p.x);
			float q = fract(p.y - now * fall * (0.9 + hash(vec2(c, 7.0)) * 0.35) + hash(vec2(c, float(i))) * 9.0);
			a += step(0.45, hash(vec2(c, 3.0 + float(i)))) * smoothstep(0.93, 0.97, q) * smoothstep(0.10, 0.03, abs(fract(p.x) - 0.5)) * (i == 0 ? 0.42 : 0.24);
		}
		float g = hash(floor(UV * 620.0) + 3.0 + beat * 7.0);
		vec4 paper = vec4(vec3(step(0.5, g)), abs(g - 0.5) * 0.17 * what.b * grain);
		COLOR = mix(paper, vec4(1.0, 0.93, 0.85, 1.0), clamp(a * what.r, 0.0, 1.0));
		COLOR.a = max(paper.a, a * what.r) * what.a;
	}
}
