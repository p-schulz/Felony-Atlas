// Lamps: they shine by themselves (vehicle lights, traffic signals, signs).
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "color.gdshaderinc"
uniform vec3 tint = vec3(1.0);
void fragment() { ALBEDO = to_output(tint * COLOR.rgb); }
