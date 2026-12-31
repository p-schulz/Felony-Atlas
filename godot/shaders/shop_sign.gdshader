// Shop signs (scripts/world/shop_signs.gd): a unit box, its front at +z. CUSTOM: x the place on the
// sheet with the painted signs (-1: too far away, colours and pictogram only), y style (0 painted
// board, 1 light box, 2 neon on dark, 3 blade with the pictogram on both sides, 4 letters
// down the front, painted lying on their side, 5 canopy over a door, 6 letters on the roof), z pictogram,
// w width / height. COLOR: the board, a: which colour the letters have.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "scaled.gdshaderinc"
uniform sampler2D sheet : filter_linear, repeat_disable;       // as painted, not decoded
uniform sampler2D icons : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 class_colour = vec3(0.2);
const vec2 GRID = vec2(4.0, 16.0);
varying flat vec4 v_inst;
varying vec3 v_own;            // -0.5 .. 0.5, 0 .. 1, 0 .. 1
varying vec3 v_pos;
varying flat vec3 v_face;

vec3 decode(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
void vertex() {
	v_inst = INSTANCE_CUSTOM; v_own = VERTEX; v_face = NORMAL;
	NORMAL = unstretched(NORMAL, MODEL_MATRIX);
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away(v_pos, FRAGCOORD.xy, 4.6) || peek_away(v_pos, FRAGCOORD.xy, 0.1))) discard;
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), albedo = COLOR.rgb * 0.6;
		int style = int(v_inst.y + 0.5), icon = int(v_inst.z + 0.5);
		bool down = style == 4, canopy = style == 5, roof = style == 6, blade = style == 3 || down, front = blade ? abs(v_face.x) > 0.5 : roof ? abs(v_face.z) > 0.5 : v_face.z > 0.5;
		vec2 p = blade ? vec2(v_face.x > 0.0 ? 1.0 - v_own.z : v_own.z, v_own.y) : vec2(v_own.x + 0.5, v_own.y);
		float glow = 0.0, rough = 0.6;
		vec3 ink = COLOR.a < 0.25 ? vec3(0.9, 0.88, 0.82) : COLOR.a < 0.5 ? vec3(0.85, 0.6, 0.16) : COLOR.a < 0.75 ? vec3(0.02, 0.022, 0.03) : vec3(0.62, 0.05, 0.04);
		vec2 q = vec2(p.x, 1.0 - p.y);
		if (down) q = vec2(q.y, 1.0 - q.x);
		vec2 dx = dFdx(q), dy = dFdy(q);
		float mark = 0.0;
		if (front) {
			if (v_inst.x >= -0.5) {
				// The sheet has no smaller copies of itself: average over the pixel by hand.
				float slot = floor(v_inst.x + 0.5);
				vec2 at = vec2(mod(slot, GRID.x), floor(slot / GRID.x));
				vec3 sum = vec3(0.0);
				for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) {
					vec2 o = q + dx * (float(i) - 1.5) * 0.25 + dy * (float(j) - 1.5) * 0.25;
					sum += decode(textureLod(sheet, (at + clamp(o, vec2(0.004, 0.012), vec2(0.996, 0.988))) / GRID, 0.0).rgb);
				}
				albedo = sum / 16.0;
			} else if (down || roof) {
				float on = step(0.3, fract(q.x * 7.0)) * step(abs(q.y - 0.5), 0.3);
				albedo = mix(vec3(0.004), COLOR.rgb * 1.2, on);
			} else {
				float w = blade ? 1.0 : v_inst.w, big = blade ? 0.74 : 0.8;
				vec2 r = (vec2((q.x - 0.5) * w, q.y - 0.5)) / big + 0.5;
				vec2 at = vec2(float(icon % 8), float(icon / 8)), k = vec2(1.0 / 8.0, 1.0 / 6.0), s = vec2(w, 1.0) / big;
				if (r.x > 0.0 && r.y > 0.0 && r.x < 1.0 && r.y < 1.0) mark = textureGrad(icons, (at + clamp(r, 0.02, 0.98)) * k, dx * s * k, dy * s * k).a;
				albedo = mix(COLOR.rgb, ink, mark);
				vec2 e = min(q, 1.0 - q) * vec2(w, 1.0); float rim = min(e.x, e.y), px = length(vec2(dx.x * w, dy.y)) + 0.001;
				albedo = mix(albedo, ink * 0.8, (1.0 - smoothstep(0.045, 0.045 + px, abs(rim - 0.07) + 0.02)) * 0.8);
			}
			if (roof && dot(albedo, vec3(0.34)) < 0.02) discard;
			glow = down || roof ? 1.9 : canopy ? 1.0 : style == 0 ? 0.22 : style == 1 ? 0.85 : style == 2 ? 1.7 : 0.75;
			rough = 0.35;
		} else if (roof) discard;
		else if (down) { albedo = vec3(0.012); }
		else if (canopy && v_face.y < -0.5) {
			// Bulbs under it, row by row, taking turns.
			vec2 m = vec2((v_own.x + 0.5) * 3.2 * v_inst.w, v_own.z * 6.0), f = fract(m) - 0.5;
			float r = length(f), on = 0.65 + 0.35 * step(0.5, fract(dot(floor(m), vec2(0.5, 0.25)) + wx_time * 0.8));
			albedo = mix(vec3(0.30, 0.22, 0.12), vec3(1.0, 0.82, 0.5), 1.0 - smoothstep(0.18, 0.26, r)); glow = (0.25 + 2.6 * (1.0 - smoothstep(0.16, 0.34, r))) * on;
		} else if (canopy && v_face.y < 0.5) {
			float s = step(0.5, fract(v_own.y * 5.0)); albedo = mix(COLOR.rgb * 0.5, vec3(0.9, 0.7, 0.35), s * 0.8); glow = 0.8 * s;
		}
		// Weather and exhaust.
		vec4 m = texture(wx_macro, vec2(v_pos.x + v_pos.z, v_pos.y) / 3.1);
		float dirt = smoothstep(0.55, 1.0, m.g) * 0.45 + 0.25 * (front ? smoothstep(0.75, 1.0, q.y) : 0.0);
		albedo *= 1.0 - 0.5 * dirt;
		vec3 light = albedo * glow * lx_night;
		float metal = 0.0;
		wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.4, 0.0, 0.0, 0.9, -1.0, 0.0);
		ALBEDO = to_output(albedo); ROUGHNESS = rough;
		SKY_LIGHT(hemisphere(n)); EMISSION = to_output(albedo * hemisphere(n) * SKY_PART + light);
	}
}
