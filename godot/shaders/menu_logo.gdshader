// Chrome lettering: sky, horizon, ground. The letters are drawn white; y0 and h in local units.
shader_type canvas_item;
render_mode unshaded;
uniform float y0 = 0.0;
uniform float h = 40.0;
uniform float glint = -1.0;
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	float a = COLOR.a, k = clamp((at.y - y0) / h, 0.0, 1.0);
	k = floor(k * 16.0) / 16.0;
	vec3 c = k < 0.5 ? mix(vec3(1.0, 0.62, 0.1), vec3(1.0, 1.0, 0.82), k * 2.0) : mix(vec3(0.5, 0.05, 0.05), vec3(1.0, 0.45, 0.1), (k - 0.5) * 2.0);
	c = mix(c, vec3(1.0), step(abs(at.x - at.y * 0.5 - glint), h * 0.12) * 0.8);
	COLOR = vec4(c, a);
}
