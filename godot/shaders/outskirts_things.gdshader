// Houses and far trees beyond the map (scripts/world/outskirts.gd). COLOR.r: 1 a roof, 0.5 leaves, 0 a wall.
// INSTANCE_CUSTOM: two numbers of its own, how high and wide a house is (/ 20 m).
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "paint.gdshaderinc"
uniform vec2 season = vec2(0.0);           // autumn, bare
uniform float red_roofs = 0.62;            // share of them: regions/*.json
varying flat vec4 v_own;
varying float v_kind;
varying vec3 v_pos;
varying vec3 v_n;
varying vec3 v_m;                          // m in its own frame
varying vec3 v_on;
void vertex() {
	v_own = INSTANCE_CUSTOM; v_kind = COLOR.r;
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_m = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); v_on = NORMAL;
}
void fragment() {
	// Nothing out there stands between the camera and the player.
	float dither = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
	if (cut_away(v_pos, FRAGCOORD.xy, 4.6) || distance(v_pos, lx_eye) < 34.0 + 14.0 * dither) discard;
	vec3 n = normalize(v_n), albedo, glow = vec3(0.0);
	float rough = 0.9, metal = 0.0, snow = 1.0;
	float b = texture(wx_noise, v_pos.xz * 0.16 + v_pos.y * 0.21).r;
	if (v_kind > 0.75) {
		albedo = v_own.x < red_roofs ? mix(vec3(0.230, 0.075, 0.042), vec3(0.310, 0.120, 0.062), v_own.y) : mix(vec3(0.085, 0.080, 0.080), vec3(0.150, 0.110, 0.085), v_own.y);
		float row = fract(v_m.y / 0.24), w = fwidth(v_m.y / 0.24);
		albedo *= (0.75 + 0.45 * b) * (1.0 - 0.3 * step(row, 0.3) * (1.0 - smoothstep(0.3, 0.9, w)));
	} else if (v_kind > 0.25) {
		albedo = mix(vec3(0.034, 0.062, 0.016), vec3(0.085, 0.125, 0.030), 0.6 * b + 0.4 * v_own.x) * (0.65 + 0.5 * clamp(v_n.y + 0.4, 0.0, 1.0));
		albedo = mix(albedo, mix(vec3(0.300, 0.150, 0.025), vec3(0.260, 0.060, 0.020), v_own.y), season.x * 0.8);
		albedo = mix(albedo, vec3(0.105, 0.085, 0.065), season.y * 0.85);
		snow = 0.8;
	} else {
		vec3 plaster = v_own.y < 0.3 ? vec3(0.52, 0.47, 0.37) : v_own.y < 0.55 ? vec3(0.55, 0.53, 0.49) : v_own.y < 0.75 ? vec3(0.42, 0.33, 0.25) : vec3(0.44, 0.40, 0.33);
		albedo = plaster * (0.72 + 0.4 * b) * mix(0.75, 1.0, smoothstep(0.8, 2.2, v_m.y));
		// Windows: a storey of 2.9 m, one every 2.3 m.
		vec2 c = vec2((abs(v_on.x) > abs(v_on.z) ? v_m.z : v_m.x) / 2.3 + 40.5, (v_m.y - 1.1) / 2.9), q = abs(fract(c) - vec2(0.5, 0.52)), w = fwidth(c) + 0.001;
		float on = (1.0 - smoothstep(0.24 - w.x, 0.24 + w.x, q.x)) * (1.0 - smoothstep(0.27 - w.y, 0.27 + w.y, q.y)) * step(0.0, c.y) * step(v_m.y, v_own.z * 20.0 - 0.7);
		on *= 1.0 - smoothstep(0.5, 1.2, max(w.x, w.y)) * 0.5;
		albedo = mix(albedo, vec3(0.045, 0.055, 0.065), on); rough = mix(rough, 0.25, on);
		float lit = step(0.62, wx_hash(floor(c) + floor(v_own.xy * 91.0) + 7.0 * step(0.0, v_on.x + v_on.z)));
		glow = mix(vec3(1.0, 0.62, 0.28), vec3(0.75, 0.80, 0.90), step(0.8, v_own.x)) * 0.55 * on * lit * smoothstep(0.35, 0.8, lx_night);
		snow = 0.5;
	}
	vec2 pw = wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.7, 0.0, 0.0, snow, -1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = to_output(albedo); ROUGHNESS = rough; SPECULAR = 0.25;
	vec3 above = hemisphere(n), coat = albedo * above * SKY_PART;
	if (wx_paint.w > 0.5 && (v_kind > 0.75 || v_kind < 0.25)) {
		float l = dot(glow, vec3(0.333));
		coat = pt_plane(floor(v_own.x * 97.0), n, v_m.y, b) * (v_kind < 0.25 ? 0.6 + 1.1 * dot(albedo, vec3(0.333)) : 1.0);
		if (wx_deco.x > 0.5) coat *= 0.22;
		glow = wx_paint_pane * min(l * 2.2, 1.0) * mix(1.0, 0.35, pt_lit(n)); above = vec3(0.0); ALBEDO = to_output(albedo * 0.3);
	}
	SKY_LIGHT(above); EMISSION = to_output(coat + glow + wx_reflect(pw, n, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), v_pos));
#ifdef DUSK
	FOG = pt_dusk(wx_sky_h, length(VERTEX));
#endif
}
