// Wasted or busted: the picture printed in ink dots on coloured paper, with lines drawing the
// eye to the middle.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = 0.0;
uniform vec3 paper : source_color = vec3(1.0, 0.3, 0.2);
uniform vec3 ink : source_color = vec3(0.06, 0.02, 0.05);
uniform float beat = 0.0;      // the lines are redrawn a few times a second
uniform float dot_px = 7.0;
void fragment() {
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec2 g = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * px / dot_px, c = fract(g) - 0.5;
	vec3 s = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	float r = sqrt(clamp(1.0 - l * 1.5, 0.0, 1.0)) * 0.78, w = 1.2 / dot_px;
	vec3 o = mix(paper, ink, smoothstep(r + w, r - w, length(c)));
	vec2 q = (SCREEN_UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float a = floor((atan(q.y, q.x) / 6.28318 + 0.5) * 130.0), h = fract(sin(a * 91.7 + beat * 17.3) * 43758.5453);
	float f = fract((atan(q.y, q.x) / 6.28318 + 0.5) * 130.0);
	float d = length(q) - 0.40 - 0.35 * h;
	o = mix(o, ink, step(0.0, d) * step(abs(f - 0.5), min(0.5, d * 1.6)));
	COLOR = vec4(mix(s, o, amount), 1.0);
}
