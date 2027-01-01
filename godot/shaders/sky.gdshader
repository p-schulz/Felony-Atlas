// The sky behind a tilted camera: the colours of the hour, the sun, the moon with its phase, stars
// and drifting clouds (scripts/world/sky.gd). At the horizon it is exactly the fog the city fades into.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled, world_vertex_coords;
#include "color.gdshaderinc"
global uniform vec3 wx_sky_z;
global uniform vec3 wx_sky_m;
global uniform vec3 wx_sky_h;
global uniform vec4 wx_paint;
uniform vec3 haze;                 // linear, the fog
uniform vec3 sun_dir;
uniform vec3 sun_tint;             // linear x energy
uniform float scatter = 0.0;       // as Environment.fog_sun_scatter
uniform vec3 moon_dir;
uniform float phase = 0.5;         // 0 new, 0.5 full, 1 new
uniform float night = 0.0;
uniform float cover = 0.3;         // of clouds
uniform float murk = 0.0;          // rain, snow and fog: nothing to be seen up there
uniform vec2 drift;
uniform float twinkle = 0.0;       // seconds, still at 0
uniform int octaves = 5;
varying vec3 v_dir;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
float fbm(vec2 p, int n) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < n; i++) { s += a * noise(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3; a *= 0.5; }
	return s / (1.0 - 2.0 * a);
}
void vertex() { v_dir = VERTEX - NODE_POSITION_WORLD; VERTEX = v_dir + CAMERA_POSITION_WORLD; }
void fragment() {
	vec3 d = normalize(v_dir);
	float up = max(d.y, 0.0), toward = max(dot(d, sun_dir), 0.0);
	// The table counts a third of the way up as the middle; seen from a street little more is ever in view.
	vec3 c = mix(wx_sky_h, wx_sky_m, smoothstep(0.02, 0.30, up));
	c = mix(c, wx_sky_z, smoothstep(0.25, 0.9, up));
	// The exposure of the day is made for streets in the shade; up here it would leave nothing but white.
	float day = 1.0 - smoothstep(0.0, 0.5, night);
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 1.0 + 0.9 * day) * mix(1.0, 0.50, day);
	vec3 low = haze + sun_tint * scatter * pow(toward, 8.0);
	float clear = 1.0 - murk;
	// Stars, fewer near the lights of the city.
	if (night > 0.3 && up > 0.03 && murk < 0.9) {
		vec2 q = vec2(atan(d.z, d.x) * 57.0, asin(d.y) * 90.0);
		vec2 cell = floor(q), f = fract(q) - 0.5;
		float h = hash(cell + 11.0), big = hash(cell + 47.0);
		vec2 off = (vec2(hash(cell + 3.0), hash(cell + 5.0)) - 0.5) * 0.7;
		float dot_ = smoothstep(0.10 + 0.10 * big * big, 0.0, length((f - off) * vec2(sqrt(max(0.05, 1.0 - d.y * d.y)), 1.0)));
		float wink = twinkle > 0.0 ? 0.75 + 0.25 * sin(twinkle * (2.0 + 3.0 * h) + h * 40.0) : 1.0;
		c += vec3(0.8, 0.88, 1.0) * dot_ * step(0.87, h) * (0.25 + 1.1 * big * big) * wink * smoothstep(0.3, 0.9, night) * smoothstep(0.03, 0.22, up) * clear;
	}
	// The moon: a lit ball, the bright side by its phase, with a few seas.
	float m = dot(d, moon_dir);
	if (night > 0.2 && m > 0.99) {
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir)), u = cross(moon_dir, r);
		vec2 q = vec2(dot(d, r), dot(d, u)) / 0.030;
		float e = dot(q, q);
		float disc = smoothstep(1.0, 0.92, e);
		vec3 n = vec3(q, sqrt(max(0.0, 1.0 - e)));
		float a = (phase - 0.5) * 6.28318;
		float lit = smoothstep(-0.05, 0.18, dot(n, vec3(sin(a), 0.0, cos(a))));
		float seas = 0.72 + 0.28 * smoothstep(0.35, 0.6, fbm(q * 2.2 + 4.0, 3));
		float k = smoothstep(0.2, 0.7, night) * clear;
		c = mix(c, vec3(1.25, 1.2, 1.05) * seas * lit + c * (1.0 - lit), disc * k);
		c += vec3(0.30, 0.32, 0.42) * exp(-e * 0.35) * 0.35 * (1.0 - abs(phase - 0.5) * 2.0) * k * (1.0 - disc);
	}
	// The sun and the glow around it.
	c += sun_tint * (pow(toward, 6.0) * 0.10 + pow(toward, 90.0) * 0.35) * clear;
	c += sun_tint * smoothstep(0.99955, 0.99975, dot(d, sun_dir)) * 5.0 * clear;
	// Clouds on a flat ceiling, thinner toward the horizon where one looks along them.
	if (up > 0.015) {
		vec2 p = d.xz / (d.y + 0.09) * 1.15 + drift;
		float n = fbm(p, octaves), edge = 1.0 - cover;
		float body = smoothstep(edge * 0.62 + 0.13, edge * 0.62 + 0.36, n);
		float thick = smoothstep(edge * 0.62 + 0.2, edge * 0.62 + 0.55, n);
		// Lit from the side of the sun: a second look a little way toward it.
		float side = octaves > 3 ? clamp((n - fbm(p + sun_dir.xz * 0.16, octaves - 1)) * 3.0 + 0.5, 0.0, 1.0) : 0.6;
		vec3 light = mix(wx_sky_m, wx_sky_h, 0.5) * mix(1.12, 0.95, day) + sun_tint * (0.10 + 0.20 * side + 0.5 * pow(toward, 12.0) * (1.0 - thick));
		vec3 shade = mix(wx_sky_z, wx_sky_m, 0.55) * mix(0.82, 0.62, cover) * mix(1.0, 0.75, day) + haze * 0.12;
		// At night the lights of the city from below.
		shade += vec3(1.0, 0.55, 0.28) * 0.035 * night;
		c = mix(c, mix(light, shade, thick * (0.45 + 0.4 * (1.0 - side))), body * smoothstep(0.015, 0.14, up) * 0.94);
	}
	c = mix(c, low, 1.0 - smoothstep(0.015, mix(0.17, 0.55, murk), up));
	c = mix(c, low, murk * 0.55);
	if (wx_paint.w > 0.0) {
		// Painted: three colours in long strokes across it, no star, no sun, no cloud with an edge.
		float around = atan(d.z, d.x);
		vec2 p = vec2(cos(around), sin(around)) * 1.6;
		float band = fbm(vec2(p.x + p.y * 0.6, up * 13.0 + p.y * 0.9) + drift * 0.3, octaves), fine = fbm(vec2(p.x * 2.5 - p.y, up * 46.0), 3);
		float h = clamp(up + 0.16 * (band - 0.5) + 0.03 * (fine - 0.5), 0.0, 1.0);
		vec3 q = mix(wx_sky_h, wx_sky_m, smoothstep(0.0, 0.17, h));
		q = mix(q, wx_sky_z, smoothstep(0.14, 0.46, h)) * (0.88 + 0.24 * fine);
		q = mix(q, low, 0.6 * murk * (1.0 - 0.7 * clamp(wx_paint.z, 0.0, 1.0)));
		q *= mix(1.0, 0.08, smoothstep(-0.005, -0.04, d.y));          // below the horizon: land that is not there yet, and it is dark
		c = mix(c, q, wx_paint.w);
	}
	if (wx_inked > 0.0 && wx_paint.z > -0.5 && wx_paint.z < 1.5) {
		// The sky of the comic: black above, red below, long clouds across it. The moon stays.
		vec2 p = vec2(d.x + d.z, d.z - d.x) / (d.y + 0.12) * vec2(0.35, 1.1) + drift;
		float band = fbm(p, 3) - 0.5, h = up + band * 0.20;
		vec3 red = mix(vec3(0.55, 0.060, 0.035), vec3(0.17, 0.012, 0.014), smoothstep(0.02, 0.16, h));
		red = mix(red, vec3(0.012, 0.007, 0.018), smoothstep(0.14, 0.50, h));
		float moon = smoothstep(0.99955, 0.99965, m) * smoothstep(0.2, 0.7, night) * clear;
		c = mix(c, mix(red, vec3(1.1, 0.8, 0.42), moon), wx_inked);
	}
	ALBEDO = to_output(max(c, vec3(0.0)));
}
