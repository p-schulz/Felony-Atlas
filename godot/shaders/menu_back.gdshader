// Behind the menu: a wet street at night that drifts by slowly, with rain in front of it and a
// patrol car somewhere around the corner. Paused: the stopped game, out of focus and bleached.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D street : source_color, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(1280.0, 720.0);
uniform float t = 0.0;
uniform float deep = 0.0;          // on the pages behind the first: darker, softer
uniform bool paused = false;
uniform float grey = 0.0;
uniform vec3 ink = vec3(1.0);       // of that grey picture
uniform vec4 veil = vec4(0.0);      // of the style of the menus

float hash(vec2 p) { p = mod(p, 289.0); return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// Streaks of one layer: columns that slant with the wind, a drop in some of them.
float rain(vec2 uv, float n, float speed, float id) {
	uv.x += uv.y * 0.12;
	float c = floor(uv.x * n), v = speed * (0.8 + 0.4 * hash(vec2(c, id)));
	float y = uv.y - t * v + hash(vec2(c, id + 3.0)) * 7.0, k = floor(y);
	float on = step(0.72, hash(vec2(c, k + id * 11.0)));
	return on * smoothstep(0.5, 0.1, abs(fract(uv.x * n) - 0.5)) * smoothstep(0.0, 0.16, fract(y)) * smoothstep(0.2, 0.16, fract(y));
}
void fragment() {
	float wide = size.x / size.y;
	vec3 c;
	if (paused) {
		c = vec3(0.0);
		for (int i = 0; i < 8; i++) { float a = float(i) * 0.785; c += textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * SCREEN_PIXEL_SIZE * 5.0, 2.5).rgb; }
		c /= 8.0;
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(l), c, 0.35) * vec3(0.66, 0.6, 0.56) * mix(0.8, 0.5, deep);
	} else {
		vec2 uv = (UV - 0.5) * 0.92;
		float pic = 16.0 / 9.0;                                // fills the window, whatever its shape
		if (wide < pic) uv.x *= wide / pic; else uv.y *= pic / wide;
		uv += 0.5 + vec2(sin(t * 0.05), cos(t * 0.037)) * 0.025 + vec2(wide < 1.0 ? 0.1 : 0.0, 0.0);
		c = textureLod(street, uv, deep * 3.0).rgb;
		// Red and blue over the wet stones, never quite in step.
		float beat = fract(t * 0.9), low = smoothstep(0.1, 0.9, UV.y) * smoothstep(1.3, 0.1, distance(UV, vec2(0.95, 0.75)));
		float red = smoothstep(0.0, 0.05, beat) * smoothstep(0.35, 0.1, beat), blue = smoothstep(0.5, 0.55, beat) * smoothstep(0.85, 0.6, beat);
		c += (0.35 * c + 0.05) * low * (vec3(1.5, 0.12, 0.08) * red + vec3(0.1, 0.3, 1.7) * blue);
		vec2 q = vec2(UV.x * wide, UV.y);
		c += vec3(0.5, 0.52, 0.6) * (0.16 * rain(q, 46.0, 1.9, 1.0) + 0.1 * rain(q * 1.7, 60.0, 2.4, 2.0));
		c *= mix(1.0, 0.42, deep);
	}
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))) * 1.25 * ink, grey);
	COLOR = vec4(mix(c, veil.rgb, veil.a), 1.0);
}
