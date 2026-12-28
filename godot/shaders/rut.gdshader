// Tyre tracks on grass and what the wheels carry on to the road (scripts/game/ruts.gd): strips from one place of a
// wheel to the next. COLOR: how strong at the start and at the end, how muddy, 1: a print on the road.
// INSTANCE_CUSTOM: born, length, metres so far, seconds it lasts.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, depth_draw_never, blend_mix;
#include "light.gdshaderinc"
global uniform float wx_wet;
global uniform float wx_snow;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float now;
varying vec4 v_mark;
varying vec4 v_run;                // length, metres so far, width, what the years have left
void vertex() {
	v_mark = COLOR;
	v_run = vec4(INSTANCE_CUSTOM.yz, length(MODEL_MATRIX[2].xyz), 1.0 - smoothstep(INSTANCE_CUSTOM.w * 0.5, INSTANCE_CUSTOM.w, now - INSTANCE_CUSTOM.x));
	if (v_run.w <= 0.0) VERTEX = vec3(0.0);
	else VERTEX += normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * 0.02;
}
void fragment() {
	if (lx_semantic > 0.5 || cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	float along = v_run.y + UV.x * v_run.x, across = (UV.y - 0.5) * v_run.z, mud = v_mark.z, road = v_mark.w;
	float far = smoothstep(0.03, 0.09, fwidth(along));
	float n = texture(noise, vec2(along * 0.31, across * 0.9 + 0.3)).r, m = texture(noise, vec2(along * 1.7, across * 2.3)).r;
	float side = abs(UV.y - 0.5) * 2.0;
	// Blocks of the tread, slanted away from the middle.
	float bar = fract(along * 7.0 + side * 0.9), tread = mix(smoothstep(0.08, 0.2, bar) * (1.0 - smoothstep(0.6, 0.74, bar)), 0.55, far);
	// The edge frays where earth was thrown up.
	float edge = 1.0 - smoothstep(0.62, 0.95, side + (n - 0.5) * mix(0.35, 0.9, mud));
	float k = mix(v_mark.x, v_mark.y, UV.x) * v_run.w * (1.0 - smoothstep(0.05, 0.3, wx_snow));
	vec3 flat_grass = mix(vec3(0.15, 0.14, 0.045), vec3(0.32, 0.25, 0.1), smoothstep(0.35, 0.65, n)) * (0.75 + 0.4 * tread);
	vec3 earth = mix(vec3(0.21, 0.128, 0.066), vec3(0.092, 0.052, 0.026), clamp(wx_wet * 0.6 + smoothstep(0.65, 0.35, m) * 0.6, 0.0, 1.0)) * (0.5 + 0.8 * tread);
	earth *= 1.0 + 0.45 * smoothstep(0.45, 0.75, side) * (1.0 - road);        // thrown up beside the wheel
	vec3 albedo = mix(flat_grass, earth, smoothstep(0.2, 0.6, mud + (m - 0.5) * 0.5));
	float a = mix(mix(0.85, 0.92, mud) * (0.8 + 0.2 * tread), tread * smoothstep(0.25, 0.55, m + k * 0.5 - 0.1) * 0.95, road);
	ALBEDO = to_output(albedo);
	ROUGHNESS = mix(0.95, 0.35, wx_wet * mud * (1.0 - road * 0.5));
	EMISSION = to_output(albedo * hemisphere(vec3(0.0, 1.0, 0.0)));
	ALPHA = clamp(a * edge * k, 0.0, 0.92);
}
