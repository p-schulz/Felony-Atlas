// A city that is painted, not built (eras/*.json, "paint"): a wall has one of two tones, whichever way it
// looks, and gives off its colour itself. Lamps and headlights still fall on it. Off for any other city.
global uniform vec4 wx_paint;      // brightness, saturation, 1: houses keep the windows they were built with (films in any city), 2: and is being painted for a story page, how far it is on
global uniform vec4 wx_paint_way;  // x, z: where the light side looks; how much of a roof shows; how high the colour climbs (m)
global uniform vec3 wx_paint_dark; // the other side
global uniform vec3 wx_paint_line; // edges towards the light
global uniform vec3 wx_paint_pane; // a lit window
// Two other hands that can paint it (World.deco_style, on trial): x: 1 a plate in black and white, 2 gouache, lit from the street;
// y: what one sees as white, whatever the exposure; z: how colourful, w: the height of the street around the player.
global uniform vec4 wx_deco;

float pt_hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
vec3 pt_ramp(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.24 ? mix(a, b, t / 0.24) : t < 0.62 ? mix(b, c, (t - 0.24) / 0.38) : mix(c, d, (t - 0.62) / 0.38);
}
// The same in the other two: airbrushed grey, or ochre, brick, plum and sea green under the lamps, all of them black further up.
vec3 dc_colour(float seed, float t) {
	float h = pt_hash(seed + 31.0);
	if (wx_deco.x < 1.5) return vec3(0.34, 0.345, 0.355) * mix(1.0, 0.70, h) * mix(exp(-3.4 * t), 0.13, 0.30 * (1.0 - t)) * wx_deco.y;
	vec3 foot = h < 0.36 ? vec3(0.40, 0.255, 0.075) : h < 0.56 ? vec3(0.27, 0.040, 0.026) : h < 0.80 ? vec3(0.20, 0.125, 0.155) : vec3(0.085, 0.155, 0.185);
	vec3 top = h < 0.36 ? vec3(0.014, 0.010, 0.008) : h < 0.56 ? vec3(0.014, 0.004, 0.006) : h < 0.80 ? vec3(0.010, 0.007, 0.014) : vec3(0.004, 0.007, 0.012);
	vec3 c = mix(top, foot, exp(-3.1 * t) * (1.0 - smoothstep(0.75, 1.0, t)));
	return max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, wx_deco.z), vec3(0.0)) * wx_deco.y;
}
// How far up that is, for anything whose house is not known.
float dc_up(float y) { return clamp((y - wx_deco.w) / 62.0, 0.0, 1.0); }
// Light and shade that no lamp throws: half rounds of light where a lamp stands by a wall, and the edge of a neighbour's
// shadow across it. at: m along the wall and up, size: of the wall. x: light, y: how much the shadow leaves.
vec2 dc_stage(float seed, vec2 at, vec2 size, float px) {
	float h = pt_hash(seed + 5.0), each = 13.0 + 7.0 * h, s = at.x - each * (0.3 + 0.4 * h), x = s - each * floor(s / each + 0.5);
	float d = length(vec2(x, at.y * 0.80)), r = 5.2 + 1.6 * h, soft = 0.10 + 1.5 * px;
	float pool = (1.0 - smoothstep(r - soft, r + soft, d)) * (0.35 + 0.65 * smoothstep(r, 0.5, d));
	float edge = at.y - (0.35 + 0.5 * pt_hash(seed + 8.0)) * max(size.y, 16.0) + (at.x - 0.5 * size.x) * mix(-1.1, 1.1, pt_hash(seed + 7.0));
	float shade = pt_hash(seed + 6.0) < 0.62 ? mix(1.0, 0.20, smoothstep(-soft, soft, edge)) : 1.0;
	return vec2(pool, shade);
}
// Blue, mauve or steel, by the number of the house: pale at the foot, dark towards the sky.
vec3 pt_colour(float seed, float t) {
	if (wx_deco.x > 0.5) return dc_colour(seed, t);
	float h = pt_hash(seed + 31.0);
	vec3 c = h < 0.42 ? pt_ramp(t, vec3(0.325, 0.302, 0.515), vec3(0.133, 0.133, 0.375), vec3(0.026, 0.026, 0.148), vec3(0.005, 0.0045, 0.029))
		: h < 0.78 ? pt_ramp(t, vec3(0.612, 0.375, 0.428), vec3(0.302, 0.148, 0.258), vec3(0.071, 0.029, 0.093), vec3(0.0155, 0.005, 0.020))
		: pt_ramp(t, vec3(0.218, 0.237, 0.349), vec3(0.071, 0.082, 0.156), vec3(0.028, 0.032, 0.070), vec3(0.005, 0.0056, 0.0178));
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	return max(mix(vec3(l), c, wx_paint.y), vec3(0.0)) * wx_paint.x;
}
// The land beyond the map sinks into the dark there and not into glowing haze: for FOG.
vec4 pt_dusk(vec3 sky, float d) { return vec4(mix(wx_paint_dark, sky * vec3(0.20, 0.16, 0.26), smoothstep(200.0, 1400.0, d) * 0.6), 0.45 + 0.5 * smoothstep(120.0, 700.0, d)); }
// 1: towards the light. A hard step, and how squarely.
float pt_lit(vec3 n) { return smoothstep(0.10, 0.14, dot(n.xz, wx_paint_way.xy)); }
// A plane of that house with no drawing on it: sills, balconies, parapets.
vec3 pt_plane(float seed, vec3 n, float high, float grain) {
	float d = dot(n.xz, wx_paint_way.xy), lit = pt_lit(n);
	vec3 c = pt_colour(seed, clamp(high / wx_paint_way.w + (grain - 0.5) * 0.5, 0.0, 1.0));
	vec3 wall = mix(wx_paint_dark, c * clamp(0.45 * d + 0.6, 0.0, 1.0), lit);
	if (wx_deco.x > 0.5) {
		// What looks down is lit from below.
		if (n.y < -0.5) return pt_colour(seed, clamp(high / wx_paint_way.w, 0.0, 1.0) * 0.5) * 1.15;
		wall = mix(c * (wx_deco.x < 1.5 ? 0.07 : 0.13), wall, lit);
	}
	if (wx_deco.x > 0.5 && n.y > 0.35) return pt_colour(seed, 0.72) * mix(0.35, 1.0, lit);
	return n.y > 0.35 ? mix(wx_paint_dark, c, wx_paint_way.z * mix(1.0, 0.35 + 1.3 * lit, smoothstep(0.98, 0.9, n.y))) : wall;
}
// People stand out from a painted city: the side towards the light shows its cloth, and an edge runs round them.
// n: normal in the world, facing: how squarely one looks at it.
vec3 pt_figure(vec3 albedo, vec3 n, float facing) {
	float lit = smoothstep(-0.25, 0.65, dot(n.xz, wx_paint_way.xy));      // round, so a softer step than a wall has
	if (wx_deco.x > 0.5) return wx_deco.y * (albedo * (0.06 + 0.42 * smoothstep(0.0, 0.25, dot(n.xz, wx_paint_way.xy))) + vec3(0.20) * smoothstep(0.45, 0.15, facing) * lit);
	return wx_paint.w * wx_paint_line * (albedo * (1.6 + 3.0 * lit) + 0.9 * smoothstep(0.60, 0.10, facing) * (0.45 + 0.55 * lit));
}
