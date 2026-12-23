// With the window over a tunnel (cut.gdshaderinc).
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled, cull_disabled;
#define CUT
#define CUTAWAY
#include "surface.gdshaderinc"
