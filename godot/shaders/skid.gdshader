// Rubber left on the street (scripts/game/skids.gd): strips from one place of a wheel to the next.
// COLOR: how strong at the start and at the end, their share of dust, unused. INSTANCE_CUSTOM: born, length, metres so far.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, depth_draw_never, blend_mix;
#include "light.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float now;
uniform float life = 75.0;
varying vec4 v_ink;                // from, to, dust, what the years have left
varying vec3 v_run;                // length, metres so far, width
void vertex() {
	v_ink = vec4(COLOR.rgb, 1.0 - smoothstep(life * 0.6, life, now - INSTANCE_CUSTOM.x));
	v_run = vec3(INSTANCE_CUSTOM.yz, length(MODEL_MATRIX[2].xyz));
	if (v_ink.w <= 0.0) VERTEX = vec3(0.0);
	else VERTEX += normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz) * 0.02;
}
void fragment() {
	if (lx_semantic > 0.5 || cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard;
	float along = v_run.y + UV.x * v_run.x, side = abs(UV.y - 0.5) * 2.0, px = fwidth(UV.y);
	// The ribs of the tread, and stones that held against it.
	float ribs = mix(0.62 + 0.38 * smoothstep(0.1, 0.5, abs(fract(UV.y * 4.0) - 0.5) * 2.0), 0.85, smoothstep(0.1, 0.3, px));
	float worn = texture(noise, vec2(along * 0.35, UV.y * 0.6)).r * 0.6 + texture(noise, vec2(along * 2.3, UV.y * 1.7)).r * 0.4;
	float a = mix(v_ink.x, v_ink.y, UV.x) * v_ink.w * ribs * smoothstep(0.2, 0.62, worn) * (1.0 - smoothstep(0.86, 1.0, side)) * (0.8 + 0.35 * smoothstep(0.3, 0.75, side));
	vec3 albedo = mix(vec3(0.012, 0.011, 0.011), vec3(0.075, 0.055, 0.036), v_ink.z);
	ALBEDO = to_output(albedo);
	ROUGHNESS = 0.6;
	EMISSION = to_output(albedo * hemisphere(vec3(0.0, 1.0, 0.0)));
	ALPHA = clamp(a, 0.0, 0.85);
}
