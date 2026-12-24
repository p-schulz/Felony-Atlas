// With the window over a tunnel (cut.gdshaderinc).
shader_type spatial;
render_mode diffuse_lambert, depth_draw_never;
#define BLEND
#define CUTAWAY
#include "surface.gdshaderinc"
