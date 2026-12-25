// Rooms (scripts/world/rooms.gd). COLOR: a tint and, in a, which look; UV in metres, on a wall v from
// its floor; UV2: x light of the lamps. Furniture: INSTANCE_CUSTOM x light, yzw its own colour.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
#include "light.gdshaderinc"
uniform vec4 m_a[64];              // colour, roughness (below 0: gives off light)
uniform vec4 m_b[64];              // size of a tile or board, joint, pattern: 0 none 1 tiles 2 bond 3 herringbone 4 ribs
uniform vec4 m_c[64];              // colour up to a height, the height
uniform vec4 m_d[64];              // layer of the sheet (-1: none), its size (m), how much they differ, dirt
uniform sampler2DArray fine : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 lamp = vec3(1.0);
uniform vec3 dim = vec3(0.07);     // where no lamp reaches
uniform vec4 beam = vec4(0.0);     // the headlight of a train: x, z, brightness
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_own;
varying flat int v_mat;

float dice(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_mat = clamp(int(COLOR.a * 63.0 + 0.5), 0, 63);
	v_own = INSTANCE_CUSTOM.x > 0.0 ? INSTANCE_CUSTOM : vec4(UV2.x, 1.0, 1.0, 1.0);
}
void fragment() {
	vec4 a = m_a[v_mat], b = m_b[v_mat], c = m_c[v_mat], d = m_d[v_mat];
	vec3 col = a.rgb * COLOR.rgb;
	if (v_mat == 1) col *= v_own.yzw;
	vec2 uv = UV, px = fwidth(UV) + 1e-5;
	bool side = abs(v_n.y) < 0.5;
	float rough = abs(a.a), n1 = texture(noise, side ? vec2(uv.x * 0.21, uv.y * 0.05) : v_pos.xz * 0.09).r, n2 = texture(noise, side ? uv * 0.7 : v_pos.xz * 0.37 + 0.12 * n1).r;
	if (d.x >= 0.0) { vec3 t = texture(fine, vec3(uv / d.y, d.x)).rgb; col *= t * 2.0; }
	bool low = side && uv.y < c.a;
	if (low) { col = c.rgb; }
	if (b.a > 0.5 && !(low && b.a > 2.5)) {
		vec2 g = uv / b.xy, id;
		if (b.a > 3.5) { float r = fract(g.x) - 0.5; col *= 0.72 + 0.5 * smoothstep(-0.35, 0.35, sin(r * 6.283)); id = floor(g); }
		else {
			vec2 e;
			if (b.a > 2.5) {
				// Herringbone: boards of n widths, turned by quarters.
				float n = floor(b.x / b.y + 0.5);
				vec2 q = uv * mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) / b.y, f = floor(q);
				float k = mod(f.x - f.y, 2.0 * n);
				vec2 fr = fract(q);
				if (k < n) { e = min(vec2(fr.x + k, fr.y), vec2(n - fr.x - k, 1.0 - fr.y)) * b.y; id = vec2(f.x - k, f.y); col *= 1.05; }
				else { float w = 2.0 * n - 1.0 - k; e = min(vec2(fr.x, fr.y + w), vec2(1.0 - fr.x, n - fr.y - w)) * b.y; id = vec2(f.x, f.y - w) + 0.5; }
			} else {
				if (b.a > 1.5) g.x += 0.5 * mod(floor(g.y), 2.0);
				id = floor(g);
				vec2 fr = fract(g); e = min(fr, 1.0 - fr) * b.xy;
			}
			vec2 w = vec2(b.z) + px * 0.7, on = (1.0 - smoothstep(vec2(b.z * 0.5), w, e)) * min(vec2(1.0), b.z * 2.0 / px);
			float seam = max(on.x, on.y);
			col *= 1.0 + (dice(id) - 0.5) * d.z;
			col *= 1.0 - 0.6 * seam; rough = mix(rough, 0.9, seam);
		}
	}
	// Dirt: stains on floors, runs on walls, dark along the skirting.
	float dirt = d.w * (side ? smoothstep(0.42, 0.75, n1) * 0.8 + 0.5 * smoothstep(0.35, 0.0, uv.y) : smoothstep(0.4, 0.8, n1) * 0.7 + smoothstep(0.55, 0.85, n2) * 0.22);
	col *= 1.0 - 0.65 * clamp(dirt, 0.0, 1.0); rough = mix(rough, 0.95, clamp(dirt, 0.0, 1.0));
	vec3 n = normalize(v_n);
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(vec3(0.27)); }
	else {
		float up = n.y < -0.5 ? 0.35 : 0.72 + 0.28 * n.y;
		vec3 lit = dim + lamp * v_own.x * up;
		vec2 q = v_pos.xz - beam.xy;
		lit += vec3(1.0, 0.95, 0.8) * beam.z / (1.0 + dot(q, q) * 0.03);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(col); ROUGHNESS = rough; SPECULAR = 0.4;
		EMISSION = to_output(a.a < 0.0 ? col * -a.a * 3.0 : col * lit);
	}
}
