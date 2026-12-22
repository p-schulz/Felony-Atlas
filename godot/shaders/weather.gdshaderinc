// Wet surfaces, puddles with ripples and sky reflections, snow (port of web/src/weather.js).
// Puddles form where a tileable noise lies below a water level; the level comes from the noise
// distribution (materials.json, puddle_levels), so wx_puddle stands for a covered fraction.
global uniform float wx_wet;
global uniform float wx_puddle;
global uniform float wx_rain;
global uniform float wx_time;
global uniform float wx_snow;
global uniform vec3 wx_sky_z;
global uniform vec3 wx_sky_m;
global uniform vec3 wx_sky_h;
global uniform vec3 wx_glow;
global uniform vec3 wx_track_box;          // x0, z0, 1 / size of the track mask
uniform sampler2D wx_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D wx_track : filter_linear_mipmap, repeat_disable, hint_default_black;

float wx_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 wx_ripple(vec2 p, float t) {
	vec2 g = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (k == 0 ? 2.2 : 3.1) + float(k) * 17.3;
		vec2 id = floor(q), f = fract(q) - 0.5;
		float h = wx_hash(id + float(k) * 5.1);
		vec2 d = f - (vec2(wx_hash(id + 3.7), wx_hash(id + 9.1)) - 0.5) * 0.5;
		float r = length(d), ph = fract(t * 0.9 + h), w = r - ph * 0.45;
		float ring = sin(w * 40.0) * exp(-w * w * 400.0) * (1.0 - ph);
		g += (r > 1e-4 ? d / r : vec2(0.0)) * ring;
	}
	return g;
}

// k: how much it darkens when wet, puddle: puddles on flat parts, bias: fills earlier, snow:
// how much settles, track: wheel tracks keep it slushy. up: how far the face looks up.
// Returns (puddle, wetness) for wx_reflect.
vec2 wx_surface(inout vec3 albedo, inout float rough, inout float metal, inout vec3 n, vec3 pos, float up, float k, float puddle, float bias, float snow, float track) {
	vec2 res = vec2(0.0), p = pos.xz;
	if (k > 0.0 && wx_wet + wx_puddle > 0.0005) {
		float flat_k = smoothstep(0.9, 0.985, up);
		float v = 0.7 * texture(wx_noise, p / 15.0).r + 0.3 * texture(wx_noise, vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 5.5).r - bias;
		float lev = wx_puddle * puddle, on = flat_k * step(0.0005, lev);
		float pud = (1.0 - smoothstep(lev - 0.012, lev + 0.004, v)) * on;
		float rim = (1.0 - smoothstep(lev, lev + 0.05, v)) * on;
		float w = clamp(max(wx_wet, rim) * k, 0.0, 1.0);
		albedo *= mix(1.0, 0.58, w) * mix(1.0, 0.4, pud);
		rough = mix(mix(rough, 0.32, w * 0.85), 0.03, pud);
		float rip = wx_rain * (0.9 * pud + 0.25 * w * flat_k);
		if (rip > 0.01) { vec2 g = wx_ripple(p, wx_time) * rip * 0.6; n = normalize(n + vec3(g.x, 0.0, g.y)); }
		res = vec2(pud, w);
	}
	if (wx_snow > 0.001 && snow > 0.0) {
		float v = 0.6 * texture(wx_noise, p * 0.09).r + 0.4 * texture(wx_noise, p * 0.41).r;
		float c = clamp(wx_snow * 1.45 - v * 0.6, 0.0, 1.0);
		float s = smoothstep(0.04, 0.32, c) * smoothstep(0.3, 0.72, up) * snow;
		if (track > 0.0) {
			vec2 t2 = texture(wx_track, (p - wx_track_box.xy) * wx_track_box.z).rg;
			float tr = max(t2.r, t2.g * 0.55) * track;         // wheel tracks, trodden footways
			float sl = tr * smoothstep(0.02, 0.25, wx_snow);
			albedo = mix(albedo, albedo * 0.62 + vec3(0.05, 0.055, 0.06), sl);
			rough = mix(rough, 0.38, sl);
			s *= 1.0 - tr * (0.93 - 0.25 * smoothstep(0.85, 1.0, wx_snow));
		}
		albedo = mix(albedo, vec3(0.85, 0.88, 0.93) * (0.92 + 0.08 * v), s);
		rough = mix(rough, 0.82, s);
		metal *= 1.0 - s;
	}
	return res;
}
// The sky (and at night the glow of the street) in puddles and on wet ground.
vec3 wx_reflect(vec2 pw, vec3 n, vec3 view_world, vec3 pos) {
	if (pw.x + pw.y < 0.001) return vec3(0.0);
	vec3 r = reflect(-view_world, n);
	float up = clamp(r.y, 0.0, 1.0);
	vec3 sky = up < 0.5 ? mix(wx_sky_h, wx_sky_m, up * 2.0) : mix(wx_sky_m, wx_sky_z, up * 2.0 - 1.0);
	sky += wx_glow * (0.55 + 0.45 * (1.0 - up)) * (0.6 + 0.4 * wx_hash(floor(pos.xz * 0.12)));
	float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(n, view_world), 0.0, 1.0), 5.0);
	return sky * f * (0.55 * pw.x + 0.1 * pw.y);
}
