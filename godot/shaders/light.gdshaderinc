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

// In Forward+ the light from the sky goes to the engine as light, so that its ambient occlusion can
// darken corners; elsewhere it is part of what a surface gives off. In fragment() only.
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
#define SKY_LIGHT(l) IRRADIANCE = vec4(l, 1.0)
const float SKY_PART = 0.0;
#else
#define SKY_LIGHT(l)
const float SKY_PART = 1.0;
#endif
