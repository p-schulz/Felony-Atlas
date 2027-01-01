// Sills, balconies, awnings and all else that stands out from the facades (core/src/view/fronts.cpp).
// COLOR: as painted, a: which stuff / 15. UV: metres on the face.
shader_type spatial;
render_mode diffuse_lambert;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
#include "paint.gdshaderinc"
uniform vec3 class_colour = vec3(0.06);
uniform vec4 you = vec4(0.0);      // the player (w: how wide what is above them opens)
const int PLAIN = 0, BARS = 1, GLASS = 2, SLATS = 3, FAN = 4, CLOTH = 5, PLANTS = 6, BOARDS = 7, METAL = 8, LAMP = 9;
varying vec3 v_pos;
varying vec3 v_n;
varying flat int v_stuff;
void vertex() { v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = NORMAL; v_stuff = int(COLOR.a * 15.0 + 0.5); COLOR.rgb = pow(COLOR.rgb, vec3(2.2)); }
float grid(vec2 px) {
	int a = int(px.x) & 3, b = int(px.y) & 3, x = a ^ b;
	return (float(((x & 1) << 3) | ((b & 1) << 2) | (x & 2) | ((b & 2) >> 1)) + 0.5) / 16.0;
}
uniform float inside = 0.0;        // m: the camera stands in a house, whose walls are not drawn from behind; nor is what hangs on them
void fragment() {
	if (!IN_SHADOW_PASS && (cut_away(v_pos, FRAGCOORD.xy, 2.6) || peek_away(v_pos, FRAGCOORD.xy, 0.1) || -VERTEX.z < inside) || bay_away(v_pos, 0.9)) discard;
	float dots = grid(FRAGCOORD.xy);
	if (you.w > 0.0 && !IN_SHADOW_PASS) {
		vec3 p = (VIEW_MATRIX * vec4(you.xyz, 1.0)).xyz;
		float s = dot(VERTEX, p) / dot(p, p), d = length(VERTEX - p * s) / max(s, 0.05);
		if (s < 0.985 && dots < 0.95 * (1.0 - smoothstep(you.w * 0.55, you.w, d))) discard;
	}
	vec3 n = normalize(v_n), albedo = COLOR.rgb;
	float rough = 0.85, metal = 0.0, sky = 0.0;
	vec2 w = fwidth(UV);
	if (v_stuff == BARS) {
		// Every 11 cm one of 2 cm; from afar as many dots as there would be bars.
		float a = abs(fract(UV.x / 0.11) - 0.5) * 2.0, far = smoothstep(0.02, 0.05, w.x);
		float solid = max(step(0.78, a), step(UV.y, 0.22));
		if (mix(solid, step(dots, 0.32), far * (1.0 - step(UV.y, 0.22))) < 0.5) discard;
		rough = 0.5;
	} else if (v_stuff == GLASS) { if (!IN_SHADOW_PASS && dots > 0.8 || IN_SHADOW_PASS && dots > 0.35) discard; albedo *= 0.55; rough = 0.1; sky = 1.0; }
	else if (v_stuff == SLATS) albedo *= mix(0.62 + 0.55 * fract(UV.y * 16.0), 0.88, smoothstep(0.02, 0.06, w.y));
	else if (v_stuff == FAN) {
		albedo *= mix(0.8 + 0.25 * step(0.4, fract(UV.y * 24.0)), 0.9, smoothstep(0.01, 0.03, w.y));
	} else if (v_stuff == CLOTH) { albedo = mix(albedo, vec3(0.72, 0.7, 0.64), step(0.5, fract(UV.x / 0.75))); rough = 0.95; }
	else if (v_stuff == PLANTS) {
		float a = texture(wx_noise, vec2(v_pos.x + v_pos.z, v_pos.y + v_pos.x * 0.7) * 1.9).r;
		if (fract(a * 7.3) < 0.18) discard;
		albedo = mix(vec3(0.05, 0.12, 0.03), albedo, step(0.56, fract(a * 5.1 + dot(floor(v_pos * 14.0), vec3(0.37, 0.71, 0.53))))) * (0.6 + 0.8 * a);
	} else if (v_stuff == BOARDS) albedo *= (0.94 + 0.1 * step(0.5, fract(UV.x))) * (1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.012 + w.x, abs(fract(UV.x + 0.5) - 0.5))));
	else if (v_stuff == METAL) { rough = 0.4; }
	float lit = v_stuff == LAMP ? smoothstep(0.2, 0.6, sin(wx_time * 3.1)) * mix(0.8, 5.0, lx_night) : 0.0;      // the red light of a tower
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = to_output(class_colour); }
	else {
		vec2 at = vec2(v_pos.x + v_pos.z, v_pos.y);
		albedo *= 0.82 + 0.36 * texture(wx_noise, at * 0.45).r;
		vec4 m = texture(wx_macro, at / 4.3);
		albedo *= 1.0 - 0.4 * smoothstep(0.6, 1.0, m.g);
		if (n.y < -0.5) albedo *= 0.75;
		wx_surface(albedo, rough, metal, n, v_pos, n.y, 0.4, 0.0, 0.0, 0.8, -1.0, 0.0);
		ALBEDO = to_output(albedo); ROUGHNESS = rough;
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), r = reflect(-view, n);
		vec3 coat = albedo * hemisphere(n) * SKY_PART, above = hemisphere(n);
		if (wx_paint.w > 0.5) {
			// What hangs on a painted wall is painted too; which house it is nobody tells us here.
			float kept = v_stuff == CLOTH || v_stuff == LAMP ? 0.5 : 0.0;
			coat = mix(pt_plane(floor(v_pos.x / 40.0) + floor(v_pos.z / 40.0), n, 14.0, 0.5) * (0.5 + 1.2 * dot(albedo, vec3(0.333))), coat, kept); above *= kept; sky *= 0.2;
			ALBEDO = to_output(albedo * mix(0.3, 1.0, kept));
		}
		SKY_LIGHT(above); EMISSION = to_output(lit * vec3(1.0, 0.05, 0.02) + coat + sky * mix(wx_sky_h, wx_sky_m, clamp(r.y * 1.5, 0.0, 1.0)) * (0.12 + 0.5 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0)));
	}
}
