// Film over the menu: grain that moves, dark corners.
shader_type canvas_item;
render_mode unshaded, blend_mul;
uniform vec2 size = vec2(1280.0, 720.0);
uniform float t = 0.0;
float hash(vec2 p) { p = mod(p, 289.0); return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float g = hash(floor(UV * size / 1.5) + floor(t * 18.0) * vec2(17.0, 31.0));
	COLOR = vec4(vec3((0.9 + 0.16 * g) * (1.0 - 0.6 * smoothstep(0.35, 0.85, length(UV - 0.5)))), 1.0);
}
