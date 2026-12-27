// Ink lines around things (OUTLINES in the options): the thing once more, a little larger, black
// and inside out, so that only its rim shows. The same width on the screen, near and far.
render_mode unshaded, cull_front, skip_vertex_transform, shadows_disabled, ambient_light_disabled;
#include "cut.gdshaderinc"
#include "scaled.gdshaderinc"
global uniform float lx_semantic;
global uniform float lx_ink;       // THICKNESS in the options, 1: as below
uniform float width = 3.2;         // px on a picture 720 px high
const vec3 INK = vec3(0.004, 0.004, 0.008);
varying vec3 v_at;

// p: the point in the world, n: the normal there. Returns the point for the camera.
vec3 grown(vec3 p, vec3 n, mat4 view, mat4 proj, vec2 screen) {
	vec3 e = (view * vec4(p, 1.0)).xyz, o = mat3(view) * n;
	float px = 2.0 / (screen.y * abs(proj[1][1])) * (abs(proj[2][3]) > 0.5 ? max(-e.z, 0.1) : 1.0);
	o.xy /= max(length(o.xy), 0.25 * length(o) + 1e-6);
	e.xy += o.xy * min(width * max(screen.y / 720.0, 0.8) * px, 0.16) * lx_ink;
	// A hand's breadth further away: lines around the thing, not between all its parts.
	return e * (1.0 + 0.06 / max(length(e), 0.1));
}
