// The towers beyond the map in a painted city (scripts/world/skyline.gd): shapes against the sky, a few windows lit.
// Nothing falls on them and no haze glows in front of them. COLOR.r: 1 a crown, no windows. INSTANCE_CUSTOM: its number, how far away.
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "light.gdshaderinc"
#include "paint.gdshaderinc"
global uniform vec3 wx_sky_h;
varying flat vec2 v_own;
varying float v_crown;
varying vec3 v_m;                  // m in its own frame
varying vec3 v_on;
varying vec3 v_n;
void vertex() {
	v_own = INSTANCE_CUSTOM.xy; v_crown = COLOR.r; v_on = NORMAL;
	v_m = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float seed = floor(v_own.x * 97.0), lit = pt_lit(v_n);
	// Each row a shade paler than the one before it, as with cut paper. The palest is still darker than the sky.
	vec3 c = mix(wx_paint_dark, pt_colour(seed, clamp(v_m.y / 150.0, 0.0, 1.0)) * 0.5, 0.25 + 0.75 * lit);
	if (wx_deco.x > 0.5) c *= 0.3;
	c = mix(c, wx_sky_h * vec3(0.26, 0.22, 0.34), 0.10 + 0.42 * v_own.y);
	if (v_crown < 0.5 && abs(v_on.y) < 0.5) {
		// Windows twice as large whenever they would be smaller than a pixel: as bright from afar, and they do not flicker.
		vec2 at = vec2((abs(v_on.x) > abs(v_on.z) ? v_m.z : v_m.x) / 3.4 + 200.0, v_m.y / 3.7), w = fwidth(at);
		float much = max(0.0, ceil(log2(max(w.x, w.y) * 1.6 + 0.001))), k = exp2(much);
		vec2 cell = floor(at / k), q = abs(fract(at / k) - 0.5);
		float side = step(0.0, v_on.x + v_on.z), on = step(pt_hash(dot(cell, vec2(1.0, 57.0)) + seed * 3.1 + side * 11.0), 0.04 + 0.10 * step(0.7, pt_hash(cell.x + seed + side)));
		c += wx_paint_pane * on * step(q.x, 0.34) * step(q.y, 0.36) * mix(0.75, 0.35, v_own.y) / (1.0 + 0.35 * much) * step(3.0, v_m.y);
	}
	ALBEDO = to_output(c);
}
