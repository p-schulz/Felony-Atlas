// Light shared by every material: the sky and the ground light a surface from above and below
// (three.js HemisphereLight; the Environment's own ambient light is off), plus the class
// colours of the semantic view.
#include "color.gdshaderinc"
global uniform vec3 lx_sky;        // linear colour x intensity / pi
global uniform vec3 lx_ground;
global uniform float lx_night;     // 0 day .. 1 night
global uniform float lx_hour;      // 0 .. 24
global uniform float lx_semantic;  // 1: flat class colours

vec3 hemisphere(vec3 n_world) { return mix(lx_ground, lx_sky, n_world.y * 0.5 + 0.5); }
