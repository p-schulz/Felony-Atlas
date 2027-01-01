// A city that is painted, not built (eras/*.json, "paint"): a wall has one of two tones, whichever way it
// looks, and gives off its colour itself. Lamps and headlights still fall on it. Off for any other city.
global uniform vec4 wx_paint;      // brightness, saturation, 1: houses keep the windows they were built with (films in any city), 2: and is being painted for a story page, how far it is on
global uniform vec4 wx_paint_way;  // x, z: where the light side looks; how much of a roof shows; how high the colour climbs (m)
global uniform vec3 wx_paint_dark; // the other side
global uniform vec3 wx_paint_line; // edges towards the light
global uniform vec3 wx_paint_pane; // a lit window

float pt_hash(float n) { return fract(sin(n * 91.3458) * 47453.5453); }
vec3 pt_ramp(float t, vec3 a, vec3 b, vec3 c, vec3 d) {
	return t < 0.24 ? mix(a, b, t / 0.24) : t < 0.62 ? mix(b, c, (t - 0.24) / 0.38) : mix(c, d, (t - 0.62) / 0.38);
}
// Blue, mauve or steel, by the number of the house: pale at the foot, dark towards the sky.
vec3 pt_colour(float seed, float t) {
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
	return n.y > 0.35 ? mix(wx_paint_dark, c, wx_paint_way.z * mix(1.0, 0.35 + 1.3 * lit, smoothstep(0.98, 0.9, n.y))) : wall;
}
// People stand out from a painted city: the side towards the light shows its cloth, and an edge runs round them.
// n: normal in the world, facing: how squarely one looks at it.
vec3 pt_figure(vec3 albedo, vec3 n, float facing) {
	float lit = smoothstep(-0.25, 0.65, dot(n.xz, wx_paint_way.xy));      // round, so a softer step than a wall has
	return wx_paint.w * wx_paint_line * (albedo * (1.6 + 3.0 * lit) + 0.9 * smoothstep(0.60, 0.10, facing) * (0.45 + 0.55 * lit));
}
