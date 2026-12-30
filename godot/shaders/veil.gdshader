// The dark a comic sequence comes out of and goes back into (Veil). What is brightest goes last and returns first, as red as
// an ember; the corners go before the middle.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float dark = 0.0;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	vec2 q = UV - 0.5;
	float l = max(c.r, max(c.g, c.b));
	float edge = mix(-0.5, 1.35, pow(dark, 1.3)) + dot(q, q) * 1.4 * dark;
	float left = smoothstep(edge, edge + 0.45, l + 0.35 * (c.r - max(c.g, c.b)));
	c *= 1.0 - 0.75 * smoothstep(0.0, 0.5, dark);
	c = mix(c, l * vec3(0.7, 0.04, 0.025), smoothstep(0.3, 0.75, dark));
	COLOR = vec4(c * left * step(dark, 0.999), 1.0);
}
