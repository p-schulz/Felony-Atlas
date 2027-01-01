// The land beyond the map (scripts/world/outskirts.gd). COLOR: a street, how built-up, water, how wooded.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "paint.gdshaderinc"
varying vec3 v_pos;
varying vec3 v_n;
const float BLOCK = 60.0;
const float STREET = 5.5;
void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = NORMAL; }
void fragment() {
	if (!IN_SHADOW_PASS && cut_away(v_pos, FRAGCOORD.xy, 4.6)) discard;
	vec2 p = vec2(v_pos.x, -v_pos.z);
	float px = max(fwidth(p.x), fwidth(p.y));
	vec3 n = normalize(v_n), albedo;
	vec4 m = texture(wx_macro, p / 170.0), f = texture(wx_macro, p / 23.0);
	float a = texture(wx_noise, p / 41.0).r, b = texture(wx_noise, p.yx / 7.0).r, c = texture(wx_noise, p / 1.3).r;
	float rough = 0.93, metal = 0.0, puddle = 0.0;
	// Meadow, as in the town: tufts, dry patches.
	albedo = mix(vec3(0.060, 0.098, 0.022), vec3(0.135, 0.180, 0.045), 0.45 * a + 0.35 * b + 0.2 * c);
	albedo = mix(albedo, vec3(0.215, 0.175, 0.075), 0.45 * smoothstep(0.55, 0.8, 0.6 * m.r + 0.4 * b));
	// Fields: strips of land, each with its own crop and its own direction of the rows.
	vec2 land = floor(p / 520.0);
	float turn = 6.2832 * wx_hash(land + 3.0);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (p + 14.0 * (vec2(m.g, m.b) - 0.5));
	vec2 plot = vec2(70.0, 170.0), id = floor(q / plot), e = (0.5 - abs(fract(q / plot) - 0.5)) * plot;
	float crop = wx_hash(id + land * 17.0), edge = min(e.x, e.y);
	vec3 field = crop < 0.28 ? vec3(0.300, 0.225, 0.085) : crop < 0.46 ? vec3(0.125, 0.085, 0.052) : crop < 0.64 ? vec3(0.078, 0.125, 0.030) : crop < 0.74 ? vec3(0.340, 0.290, 0.040) : albedo;
	float rows = 0.5 + 0.5 * sin(q.x * 6.2832 / 1.6);
	field *= 1.0 - (crop < 0.74 ? 0.28 : 0.0) * rows * (1.0 - smoothstep(0.25, 0.8, px));
	field *= 0.78 + 0.44 * (0.6 * a + 0.4 * b);
	float open = (1.0 - smoothstep(0.02, 0.2, COLOR.g)) * (1.0 - smoothstep(0.1, 0.5, COLOR.a));
	albedo = mix(albedo, field, open * smoothstep(1.0, 2.6 + px, edge));
	albedo = mix(albedo, vec3(0.040, 0.055, 0.018) * (0.7 + 0.6 * b), smoothstep(0.35, 0.6, COLOR.a + 0.3 * (b - 0.5)));
	// Suburbs: side streets around the blocks, yards and gardens between.
	float town = smoothstep(0.10, 0.24, COLOR.g + 0.1 * (a - 0.5));
	vec2 g = fract(p / BLOCK) * BLOCK, w = vec2(fwidth(p.x), fwidth(p.y)) + 0.05;
	float yard = smoothstep(0.42, 0.62, 0.6 * f.r + 0.4 * b);
	albedo = mix(albedo, mix(albedo * 0.95, vec3(0.185, 0.170, 0.145) * (0.7 + 0.5 * b), yard), town);
	vec2 in_street = 1.0 - smoothstep(vec2(STREET) - w, vec2(STREET) + w, abs(g - STREET * 0.5) + STREET * 0.5);
	vec2 in_walk = 1.0 - smoothstep(vec2(STREET + 1.8) - w, vec2(STREET + 1.8) + w, abs(g - STREET * 0.5) + STREET * 0.5);
	float street = max(in_street.x, in_street.y) * town, walk = max(in_walk.x, in_walk.y) * town;
	albedo = mix(albedo, vec3(0.235, 0.225, 0.205) * (0.8 + 0.35 * b), walk);
	vec3 tar = vec3(0.078, 0.078, 0.080) * (0.72 + 0.5 * (0.5 * a + 0.3 * b + 0.2 * c));
	float road = step(0.5, COLOR.r);
	street = max(street, road);
	albedo = mix(albedo, tar, street);
	rough = mix(rough, 0.86, street); puddle = 0.6 * street;
	vec2 pw;
	if (COLOR.b > 0.5) {
		vec2 u = p / 9.0 + vec2(0.03, 0.02) * wx_time;
		float r = texture(wx_noise, u).r;
		n = normalize(n + vec3(texture(wx_noise, u + vec2(0.02, 0.0)).r - r, 0.0, texture(wx_noise, u + vec2(0.0, 0.02)).r - r) * 0.5 * (1.0 - smoothstep(0.3, 2.0, px)));
		albedo = vec3(0.022, 0.052, 0.062); rough = 0.12;
		pw = vec2(1.0, 0.0);
	} else pw = wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.8, puddle, 0.0, 1.0, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = to_output(albedo);
	ROUGHNESS = rough; SPECULAR = 0.3;
	SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART + wx_reflect(pw, n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), v_pos));
#ifdef DUSK
	FOG = pt_dusk(wx_sky_h, length(VERTEX));
#endif
}
