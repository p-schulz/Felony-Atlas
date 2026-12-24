// Water spreading from a broken hydrant (scripts/game/fountains.gd). grown: 0 .. 1.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, depth_draw_never, blend_mix, shadows_disabled;
#include "light.gdshaderinc"
#include "weather.gdshaderinc"
uniform float grown = 0.0;
varying vec3 v_pos;
void vertex() { VERTEX += normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * 0.03; v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (lx_semantic > 0.5 || cut_away(v_pos, FRAGCOORD.xy, 4.6)) discard;
	float d = length(UV - 0.5) * 2.0, a = texture(wx_noise, v_pos.xz / 9.0).r, b = texture(wx_noise, v_pos.zx / 2.6).r;
	float edge = grown - d + (a - 0.5) * 0.7 * grown + (b - 0.5) * 0.15;
	float t = TIME * 3.0, r = sin(d * 60.0 - t * 4.0) * exp(-d * 3.0);
	vec3 n = normalize(vec3(0.06 * r + 0.1 * (texture(wx_noise, v_pos.xz * 0.6 + t * 0.03).r - 0.5), 1.0, 0.1 * (texture(wx_noise, v_pos.zx * 0.6 - t * 0.02).r - 0.5)));
	vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), up = reflect(-view, n);
	float fres = 0.05 + 0.7 * pow(1.0 - clamp(dot(n, view), 0.0, 1.0), 4.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = to_output(vec3(0.02, 0.026, 0.03)); ROUGHNESS = 0.08; SPECULAR = 0.6;
	EMISSION = to_output(mix(wx_sky_h, wx_sky_z, clamp(up.y, 0.0, 1.0)) * fres + vec3(0.25) * max(r, 0.0) * hemisphere(n));
	ALPHA = 0.62 * smoothstep(0.0, 0.12, edge);
}
