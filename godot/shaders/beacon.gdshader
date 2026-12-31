// Lamps of works and airports (works.gd): a spot that faces the eye and keeps a few pixels far away.
// INSTANCE_CUSTOM: kind of rhythm (0 steady, 1 slow warning, 2 strobe, 3 turning beacon), phase, size, how much by day.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
uniform float night = 0.0;
uniform float flicker = 1.0;       // 0: the switch for flashing lights is off
varying float v_on;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 c = INSTANCE_CUSTOM;
	vec4 q = VIEW_MATRIX * vec4(at, 1.0);
	float on = 1.0;
	if (c.x > 2.5) { float a = fract(TIME * 0.17); vec2 to = normalize((INV_VIEW_MATRIX[3].xyz - at).xz + 1e-4); on = mix(0.6, 0.2 + 1.8 * pow(max(0.0, abs(cos((a + c.y) * TAU - atan(to.y, to.x)))), 24.0), flicker); }
	else if (c.x > 1.5) on = mix(0.35, 1.8 * exp(-14.0 * fract(TIME * 1.1 + c.y)), flicker);
	else if (c.x > 0.5) on = mix(0.7, smoothstep(0.05, 0.3, 0.5 + 0.5 * sin(TIME * 2.6 + c.y * TAU)), flicker);
	v_on = on * mix(c.w, 1.0, night);
	float far = PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : -q.z;
	float r = c.z * (0.6 + 1.1 * night) * (1.0 + 0.4 * (on - 1.0)) + far * mix(0.0022, 0.0045, night);
	q.xy += VERTEX.xz * 2.0 * r;
	q.xyz += normalize(-q.xyz) * min(0.5, 0.3 * length(q.xyz));
	POSITION = PROJECTION_MATRIX * q;
}
void fragment() {
	if (cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6) || peek_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 0.1)) discard;
	float d = length(UV - 0.5) * 2.0, core = smoothstep(0.22, 0.06, d), halo = pow(max(0.0, 1.0 - d), 2.0);
	ALBEDO = to_output((COLOR.rgb * halo + mix(COLOR.rgb, vec3(1.0), 0.18) * core * 1.8) * v_on);
	ALPHA = clamp(halo + core, 0.0, 1.0);
}
