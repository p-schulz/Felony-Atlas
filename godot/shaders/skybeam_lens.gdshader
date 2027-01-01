// The glass of a searchlight.
shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "color.gdshaderinc"
uniform float strength = 0.0;
uniform vec3 tint = vec3(1.0, 0.86, 0.66);
void fragment() { ALBEDO = to_output(tint * 2.2 * strength); }
