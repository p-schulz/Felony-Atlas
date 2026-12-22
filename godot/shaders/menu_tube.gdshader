// The picture tube: a darker line under every fat pixel, dim corners.
shader_type canvas_item;
render_mode unshaded, blend_mul;
uniform vec2 size = vec2(320.0, 240.0);
void fragment() {
	vec2 q = UV - 0.5;
	COLOR = vec4(vec3((fract(UV.y * size.y) > 0.6 ? 0.8 : 1.0) * (1.0 - 0.75 * smoothstep(0.32, 0.8, length(q)))), 1.0);
}
