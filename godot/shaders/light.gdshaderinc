// Light shared by every material: the sky and the ground light a surface from above and below
// (three.js HemisphereLight; the Environment's own ambient light is off), plus the class
// colours of the semantic view.
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
global uniform vec3 lx_sky;        // linear colour x intensity / pi
global uniform vec3 lx_ground;
global uniform vec3 lx_lamp;       // the lamps in a tunnel
global uniform float lx_night;     // 0 day .. 1 night
global uniform float lx_hour;      // 0 .. 24
global uniform float lx_semantic;  // 1: flat class colours

vec3 hemisphere(vec3 n_world) { return mix(lx_ground, lx_sky, n_world.y * 0.5 + 0.5); }
// The same for what moves: with the player in the tunnel it is lit by the lamps there.
vec3 light_in(vec3 n_world, vec3 p) { return lx_cut.w > 0.0 && p.y < lx_cut.y + 4.6 ? lx_lamp * (0.62 + 0.38 * n_world.y) : hemisphere(n_world); }

// The clouds of sky.gdshader keep the sun off as they drift over the city (SkyDome.shade). Only the engine's own lights
// are dimmed: what comes from the sky is worked out here and stays.
global uniform vec4 lx_cloud;      // drift, how much sun they keep off (0: none), from which density on
global uniform vec2 lx_slant;      // x, z of the way to the sun per metre up
float cl_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float cl_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cl_hash(i), cl_hash(i + vec2(1.0, 0.0)), f.x), mix(cl_hash(i + vec2(0.0, 1.0)), cl_hash(i + vec2(1.0)), f.x), f.y);
}
float sunlit(vec3 p) {
	if (lx_cloud.z <= 0.0 || p.y < -2.0) return 1.0;
	vec2 q = (p.xz - lx_slant * p.y) / 190.0 + lx_cloud.xy;
	float n = cl_noise(q) * 0.571;
	q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q + 7.3; n += cl_noise(q) * 0.286;
	q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q + 7.3; n += cl_noise(q) * 0.143;
	return 1.0 - lx_cloud.z * smoothstep(lx_cloud.w, lx_cloud.w + 0.12, n);
}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define DIM(c, k) c *= pow(k, 0.4545)
#else
#define DIM(c, k) c *= k
#endif

// After ALBEDO. In Forward+ the light from the sky goes to the engine as light, so that its ambient occlusion can
// darken corners; elsewhere it is part of what a surface gives off. In fragment() only.
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
#define SKY_LIGHT(l) { float sl = sunlit((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); DIM(ALBEDO, sl); IRRADIANCE = vec4((l) / sl, 1.0); }
const float SKY_PART = 0.0;
#else
#define SKY_LIGHT(l) { float sl = sunlit((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); DIM(ALBEDO, sl); }
const float SKY_PART = 1.0;
#endif
