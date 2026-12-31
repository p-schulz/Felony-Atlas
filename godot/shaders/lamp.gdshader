// Lamps: they shine by themselves (vehicle lights, traffic signals, signs).
shader_type spatial;
render_mode unshaded, shadows_disabled;
stencil_mode write, compare_always, 1;      // it moves: ink_things.gdshader
#include "color.gdshaderinc"
#include "cut.gdshaderinc"
#include "scaled.gdshaderinc"
uniform vec3 tint = vec3(1.0);
uniform bool boxed = false;
void vertex() { if (boxed) round_box(VERTEX, NORMAL, MODEL_MATRIX); }
void fragment() { if (!IN_SHADOW_PASS && cut_away((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, FRAGCOORD.xy, 4.6)) discard; ALBEDO = to_output(tint * COLOR.rgb); }
