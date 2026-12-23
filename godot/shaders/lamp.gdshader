// Lamps: they shine by themselves (vehicle lights, traffic signals, signs).
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "color.gdshaderinc"
#include "scaled.gdshaderinc"
uniform vec3 tint = vec3(1.0);
uniform bool boxed = false;
void vertex() { if (boxed) round_box(VERTEX, NORMAL, MODEL_MATRIX); }
void fragment() { ALBEDO = to_output(tint * COLOR.rgb); }
