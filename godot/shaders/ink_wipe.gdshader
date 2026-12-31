// Ink that runs off a page of the menu (StartMenu._wipe): a slanted front with a brushed, ragged edge.
shader_type canvas_item;
render_mode unshaded;
uniform float k = 0.0;         // 0 all of it black, 1 gone
uniform float way = 1.0;       // 1: off to the right, -1: to the left
uniform float seed = 0.0;
uniform vec2 shape = vec2(1280.0, 720.0);
float hash(float p) { return fract(sin(p * 91.7 + seed) * 437.5); }
void fragment() {
	vec2 p = vec2(way > 0.0 ? UV.x : 1.0 - UV.x, UV.y) * vec2(shape.x / shape.y, 1.0);
	float rows = p.y * 26.0, i = floor(rows), hair = mix(hash(i), hash(i + 1.0), smoothstep(0.0, 1.0, fract(rows)));
	float fine = hash(floor(p.y * 140.0) + 300.0), wide = shape.x / shape.y;
	float front = mix(-0.45, wide + 0.35, k * k * (3.0 - 2.0 * k)) + 0.22 * (p.y - 0.5) + 0.26 * hair + 0.07 * fine;
	float a = step(front, p.x);
	COLOR = vec4(mix(vec3(0.78, 0.094, 0.078), vec3(0.027, 0.024, 0.039), step(front + 0.014 + 0.03 * hair, p.x)), a);
}
