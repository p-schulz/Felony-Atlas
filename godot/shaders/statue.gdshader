// Statues (scripts/world/monuments.gd): bronze, green bronze, sandstone, marble, steel, red lacquer, gold.
// COLOR.r: how much room there is before a corner, for dirt and patina.
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform vec3 class_colour = vec3(0.2);
uniform int made = 0;
varying float v_open;
varying vec3 v_pos;
varying vec3 v_n;

void vertex() {
	v_open = COLOR.r;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize(v_n), albedo;
		float a = texture(wx_noise, v_pos.xz * 0.9 + v_pos.y * 0.37).r, b = texture(wx_noise, v_pos.zy * 2.3 + v_pos.x * 0.7).r;
		// Rain runs down it: streaks that are long in height.
		float run = texture(wx_noise, vec2((v_pos.x + v_pos.z) * 2.1, v_pos.y * 0.16)).r, rough = 0.85, metal = 0.0;
		float pit = 1.0 - v_open;
		if (made <= 1) {
			vec3 bare = mix(vec3(0.085, 0.052, 0.026), vec3(0.165, 0.104, 0.052), b), green = mix(vec3(0.130, 0.270, 0.215), vec3(0.235, 0.405, 0.330), a);
			float k = smoothstep(0.42, 0.62, 0.45 * run + 0.3 * a + 0.35 * max(n.y, 0.0) + 0.25 * pit);
			k = made == 1 ? mix(0.55, 1.0, k) : k * 0.34;
			albedo = mix(bare, green, k) * (0.45 + 0.55 * v_open); rough = mix(0.42, 0.85, k); metal = 0.35 * (1.0 - k);
		} else if (made <= 3) {
			albedo = made == 2 ? mix(vec3(0.335, 0.270, 0.190), vec3(0.455, 0.385, 0.285), b) : mix(vec3(0.520, 0.515, 0.490), vec3(0.640, 0.635, 0.610), b);
			albedo *= mix(0.34, 1.0, smoothstep(0.2, 0.85, v_open)) * mix(0.66, 1.0, smoothstep(0.34, 0.58, run + 0.15 * n.y));
			rough = made == 2 ? 0.92 : 0.62;
		} else if (made == 4) { albedo = vec3(0.34, 0.35, 0.36) * (0.8 + 0.3 * b) * (0.6 + 0.4 * v_open); rough = 0.3; metal = 0.6; }
		else if (made == 5) { albedo = vec3(0.400, 0.030, 0.022) * (0.75 + 0.35 * a) * (0.55 + 0.45 * v_open); rough = 0.38; }
		else { albedo = mix(vec3(0.480, 0.290, 0.070), vec3(0.620, 0.400, 0.120), b) * (0.5 + 0.5 * v_open); rough = 0.32; metal = 0.55; }
		vec2 pw = wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.6, 0.0, 0.0, 0.9, -1.0, 0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(albedo); ROUGHNESS = rough; METALLIC = metal;
		vec3 to_eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 sheen = made == 2 || made == 3 ? vec3(0.0) : hemisphere(reflect(-to_eye, n)) * (albedo * 0.7 + 0.03) * (1.0 - rough) * v_open;
		SKY_LIGHT(hemisphere(n) * (0.4 + 0.6 * v_open)); EMISSION = to_output(albedo * hemisphere(n) * (0.4 + 0.6 * v_open) * SKY_PART + sheen + wx_reflect(pw, n, to_eye, v_pos));
	}
}
