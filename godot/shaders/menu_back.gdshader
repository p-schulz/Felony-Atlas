// Behind the menu, in fat pixels: a city from above rolling by at night, or (paused) the
// stopped game in two colours. Ordered dither down to a few shades, as if there were 256 colours.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 size = vec2(320.0, 240.0);   // in fat pixels
uniform float t = 0.0;
uniform bool paused = false;

float bayer(ivec2 p) {
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[(p.x & 3) + (p.y & 3) * 4]) + 0.5) / 16.0;
}
float hash(vec2 p) { p = mod(p, 289.0); return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
const vec2 BLOCK = vec2(76.0, 60.0);
const float STREET = 15.0;

// Two lanes of cars on a street: x along it, y across (0..STREET), id of the street.
vec3 cars(float x, float y, float id) {
	vec3 c = vec3(0.0);
	for (int k = 0; k < 2; k++) {
		float dir = k == 0 ? 1.0 : -1.0, lane = k == 0 ? 4.0 : 11.0, v = 14.0 + 22.0 * hash(vec2(id, float(k)));
		float u = x * dir - floor(t * v) + hash(vec2(id, float(k) + 7.0)) * 90.0, n = floor(u / 72.0), a = u - n * 72.0;
		if (hash(vec2(n, id + float(k) * 31.0)) < 0.35) continue;
		float w = abs(y + 0.5 - lane);
		vec3 paint = 0.25 + 0.6 * vec3(hash(vec2(n, 1.0)), hash(vec2(n, 2.0)), hash(vec2(n, 3.0)));
		if (a < 9.0 && w < 2.6) c = a > 2.0 && a < 6.0 && w < 1.6 ? paint * 0.35 : paint;
		if (a < 1.0 && w > 1.0 && w < 2.6) c = vec3(1.0, 0.05, 0.05);
		if (a >= 9.0 && a < 25.0 && w < 2.5 + (a - 9.0) * 0.16) c += vec3(0.75, 0.62, 0.3) * (1.0 - (a - 9.0) / 16.0);
	}
	return c;
}
vec3 city(vec2 p) {
	vec2 q = floor(p + vec2(t * 5.0, t * 8.0)), b = floor(q / BLOCK), a = q - b * BLOCK;
	bool sx = a.x < STREET, sy = a.y < STREET;
	vec3 c = vec3(0.10, 0.10, 0.13);
	if (sx || sy) {
		if (sx != sy) {
			float along = sx ? a.y : a.x, across = sx ? a.x : a.y;
			if (across == 7.0 && mod(along, 8.0) < 4.0) c = vec3(0.42, 0.38, 0.2);
			if (across < 1.0 || across > STREET - 2.0) c = vec3(0.2, 0.19, 0.22);
			c += sx ? cars(q.y, a.x, b.x) : cars(q.x, a.y, b.y + 50.0);
		}
		// Street lamps at the corners.
		c += vec3(0.5, 0.33, 0.12) * max(0.0, 1.0 - length(a - vec2(STREET)) / 22.0);
		return c;
	}
	a -= STREET;
	vec2 lots = vec2(2.0 + floor(hash(b) * 2.0), 2.0), lot = (BLOCK - STREET) / lots, l = floor(a / lot), i = a - l * lot;
	float r = hash(b * 7.0 + l);
	if (hash(b + 90.0) < 0.14) {          // a park
		float leaf = hash(floor(q / 5.0));
		return leaf > 0.55 ? vec3(0.05, 0.24, 0.12) : vec3(0.07, 0.15, 0.09);
	}
	if (i.x < 2.0 || i.y < 2.0) return vec3(0.07, 0.07, 0.1);
	vec3 roof = mix(vec3(0.17, 0.13, 0.22), vec3(0.34, 0.16, 0.14), r) * (0.7 + 0.6 * hash(l + b));
	if (i.x < 3.0 || i.y < 3.0) roof *= 1.7;                                    // lit edge
	if (i.x > lot.x - 5.0 || i.y > lot.y - 5.0) {                                // the walls towards us, with windows
		roof *= 0.4;
		if (mod(i.x + i.y, 4.0) < 2.0 && hash(floor(q / 2.0)) > 0.55) roof = vec3(0.85, 0.62, 0.2);
	} else if (r > 0.5 && abs(i.x - lot.x * 0.4) < 3.0 && abs(i.y - lot.y * 0.45) < 3.0) roof *= 1.6;
	return roof;
}
void fragment() {
	vec2 p = floor(UV * size);
	float d = bayer(ivec2(p)) - 0.5;
	vec3 c;
	if (paused) {
		float l = dot(textureLod(screen, SCREEN_UV + (p + 0.5 - UV * size) / size, 0.0).rgb, vec3(0.299, 0.587, 0.114));
		l = floor(clamp(l * 0.75, 0.0, 1.0) * 6.0 + 0.5 + d) / 6.0;
		c = mix(vec3(0.02, 0.02, 0.08), vec3(0.32, 0.36, 0.62), l);
	} else {
		c = city(p);
		// A police car somewhere below: red and blue over the roofs.
		vec2 at = size * vec2(0.5 + 0.45 * sin(t * 0.21), 0.6 + 0.35 * cos(t * 0.17));
		c += (fract(t * 1.6) < 0.5 ? vec3(0.65, 0.02, 0.06) : vec3(0.05, 0.12, 0.8)) * max(0.0, 1.0 - length(p - at) / 85.0);
		c *= mix(vec3(0.6, 0.65, 1.25), vec3(1.35, 0.75, 0.6), p.y / size.y) * 0.8;
		c = floor(clamp(c, 0.0, 1.0) * 7.0 + 0.5 + d) / 7.0;
	}
	COLOR = vec4(c, 1.0);
}
