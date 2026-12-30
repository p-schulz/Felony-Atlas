// The finished comic page, without its words, as Options > Graphics > Tools > Comic picture wants it.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float brightness = 1.0; // lifts the dark more than the light
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float warmth = 0.0;     // -1 blue .. 1 orange
uniform float vignette = 0.0;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	c = pow(max(c, 0.0), vec3(1.0 / brightness));
	c = clamp((c - 0.42) * contrast + 0.42, 0.0, 1.0);
	c = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, saturation), 0.0);
	c *= vec3(1.0 + 0.22 * warmth, 1.0 + 0.03 * warmth, 1.0 - 0.26 * warmth);
	vec2 q = UV - 0.5;
	c *= 1.0 - vignette * smoothstep(0.12, 0.55, dot(q, q) * 1.15);
	COLOR = vec4(c, 1.0);
}
