// Rooms (scripts/world/rooms.gd). COLOR: a tint and, in a, which look; UV in metres, on a wall v from
// its floor; UV2: x light of the lamps. Furniture: INSTANCE_CUSTOM x light, yzw its own colour.
shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
#include "light.gdshaderinc"
uniform vec4 m_a[64];              // colour, roughness (below 0: gives off light)
uniform vec4 m_b[64];              // size of a tile or board, joint, pattern: 0 none 1 tiles 2 bond 3 herringbone 4 ribs
uniform vec4 m_c[64];              // colour up to a height, the height
uniform vec4 m_d[64];              // layer of the sheet (-1: none), its size (m), how much they differ, dirt
uniform vec4 m_e[64];              // grain of wood, blotches, scratches, how deep the relief is
uniform sampler2DArray fine : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 lamp = vec3(1.0);
uniform vec3 dim = vec3(0.07);     // where no lamp reaches
uniform vec4 beam = vec4(0.0);     // the headlight of a train: x, z, brightness
varying vec3 v_pos;
varying vec3 v_n;
varying vec4 v_own;
varying float v_nook;              // furniture: how open a corner is
varying flat int v_mat;

// Bumps the normal by a height; from the slope on the screen, so it needs no tangents.
vec3 bump(vec3 n, vec3 p, float h, float by) {
	vec3 dx = dFdx(p), dy = dFdy(p), a = cross(dy, n), b = cross(n, dx);
	float det = dot(dx, a);
	return normalize(abs(det) * n - sign(det) * by * (dFdx(h) * a + dFdy(h) * b) + n * 1e-9);
}
float dice(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_mat = clamp(int(COLOR.a * 63.0 + 0.5), 0, 63);
	v_nook = INSTANCE_CUSTOM.x > 0.0 ? 0.3 + 0.7 * UV2.x : 1.0;
	v_own = INSTANCE_CUSTOM.x > 0.0 ? INSTANCE_CUSTOM : vec4(UV2.x, 1.0, 1.0, 1.0);
}
void fragment() {
	vec4 a = m_a[v_mat], b = m_b[v_mat], c = m_c[v_mat], d = m_d[v_mat], e4 = m_e[v_mat];
	d.z *= 1.0 - 0.85 * wx_inked; e4.xy *= 1.0 - 0.85 * wx_inked;      // planes, not grain
	float seam = 0.0;
	vec2 cell = vec2(0.5);             // where on the tile, 0 .. 1
	vec2 along = vec2(0.0);            // on a board: along it and across, m
	vec3 col = a.rgb * COLOR.rgb;
	if (v_mat == 1) col *= v_own.yzw;
	else if (c.a < -1.5) col *= mix(vec3(dot(v_own.yzw, vec3(0.33))), v_own.yzw, 0.7) + 0.02;      // cloth has faded
	vec2 uv = UV, px = fwidth(UV) + 1e-5;
	bool side = abs(v_n.y) < 0.5;
	float rough = abs(a.a), n1 = texture(noise, side ? vec2(uv.x * 0.21, uv.y * 0.05) : v_pos.xz * 0.09).r, n2 = texture(noise, side ? uv * 0.7 : v_pos.xz * 0.37 + 0.12 * n1).r;
	if (d.x >= 0.0) { vec3 t = texture(fine, vec3(uv / d.y, d.x)).rgb; col *= mix(t * 2.0, vec3(1.0), 0.8 * wx_inked); }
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
				if (k < n) { along = vec2(fr.x + k, fr.y) * b.y; e = min(vec2(fr.x + k, fr.y), vec2(n - fr.x - k, 1.0 - fr.y)) * b.y; id = vec2(f.x - k, f.y); col *= 1.05; }
				else { float w = 2.0 * n - 1.0 - k; along = vec2(fr.y + w, fr.x) * b.y; e = min(vec2(fr.x, fr.y + w), vec2(1.0 - fr.x, n - fr.y - w)) * b.y; id = vec2(f.x, f.y - w) + 0.5; }
			} else {
				if (b.a > 1.5) g.x += 0.5 * mod(floor(g.y), 2.0);
				id = floor(g);
				vec2 fr = fract(g); along = fr * b.xy; cell = fr; e = min(fr, 1.0 - fr) * b.xy;
			}
			vec2 w = vec2(b.z) + px * 0.7, on = (1.0 - smoothstep(vec2(b.z * 0.5), w, e)) * min(vec2(1.0), b.z * 2.0 / px);
			seam = max(on.x, on.y);
			col *= 1.0 + (dice(id) - 0.5) * d.z;
			if (e4.x > 0.0) {
				// Boards: long fibres, each board cut from another place, now and then a knot.
				vec2 q = along * vec2(0.35, 4.2) + dice(id) * vec2(7.0, 3.0);
				float g1 = texture(noise, q).r, g2 = texture(noise, q * vec2(2.0, 2.7) + 0.4).r;
				col *= 1.0 + e4.x * ((g1 - 0.5) * 1.5 + (g2 - 0.5) * 0.7);
				rough = mix(rough, 0.85, 0.5 * g2);
			}
			// Dirt gathers along the joints; some tiles are chipped at the corner.
			vec2 rim = smoothstep(vec2(0.05), vec2(0.0), e);
			col *= 1.0 - 0.28 * d.w * max(rim.x, rim.y) * smoothstep(0.3, 0.7, n2);
			float knock = dice(id + 3.7);
			if (e4.x <= 0.0 && e4.z > 0.0 && knock > 0.88) {
				// One corner, never more than a sixth of the tile.
				vec2 from = abs(cell - step(vec2(0.97, 0.94), vec2(knock, fract(knock * 57.0)))) * b.xy;
				float big = min(0.1, min(b.x, b.y) * 0.17), chip = smoothstep(big * 0.25, 0.0, from.x + from.y * (0.6 + 0.8 * fract(knock * 91.0)) - big * (0.5 + n2)); col = mix(col, col * 0.5, chip); seam = max(seam, chip);
			}
			col *= 1.0 - 0.6 * seam; rough = mix(rough, 0.9, seam);
		}
	}
	// Paint and plaster: blotches of wear, and scratches down to what is below.
	if (e4.y > 0.0 || e4.z > 0.0) {
		vec2 w = side ? uv : v_pos.xz;
		float b1 = texture(noise, w * 0.13 + 0.31).r, b2, b3;
		// Two sheets, turned against each other and bent by the coarse one: no pattern to be seen from above.
		vec2 t = w + vec2(b1, n1) * 0.7;
		b2 = 0.5 + 0.7 * (texture(noise, t * mat2(vec2(0.62, 0.38), vec2(-0.38, 0.62))).r + texture(noise, t.yx * mat2(vec2(0.31, -0.93), vec2(0.93, 0.31)) + 0.37).r - 1.0);
		b3 = 0.5 + 0.7 * (texture(noise, t * mat2(vec2(1.7, 2.3), vec2(-2.3, 1.7))).r + texture(noise, t * mat2(vec2(2.9, -1.1), vec2(1.1, 2.9)) + 0.61).r - 1.0);
		col *= 1.0 + e4.y * ((b1 - 0.5) * 0.9 + (b2 - 0.5) * 0.7 + (b3 - 0.5) * 0.45);
		if (side) {
			// Runs from above, bare plaster over the panelling, black from hands and bags.
			float run = smoothstep(0.55, 0.8, texture(noise, vec2(uv.x * 1.3, uv.y * 0.07)).r) * smoothstep(0.6, 2.8, uv.y);
			col *= 1.0 - 0.45 * e4.y * run;
			float bare = smoothstep(0.62, 0.66, b2 * 0.55 + b1 * 0.55) * e4.z;
			col = mix(col, mix(col * 0.55, vec3(0.25, 0.22, 0.18), 0.5), bare * 0.7);
			seam = max(seam, bare * 0.5);
		}
		vec2 q = w * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
		float s1 = abs(texture(noise, q * vec2(0.16, 1.1)).r - 0.5), s2 = abs(texture(noise, q.yx * vec2(0.21, 1.4) + 0.5).r - 0.5);
		float cut = (smoothstep(0.016, 0.004, s1) + smoothstep(0.014, 0.004, s2)) * smoothstep(0.45, 0.65, b1) * e4.z;
		col *= 1.0 - 0.4 * clamp(cut, 0.0, 1.0); rough = mix(rough, 0.9, 0.5 * clamp(cut, 0.0, 1.0));
	}
	// Dirt: stains on floors, runs on walls, dark along the skirting.
	float dirt = d.w * (side ? smoothstep(0.42, 0.75, n1) * 0.8 + 0.5 * smoothstep(0.35, 0.0, uv.y) : smoothstep(0.4, 0.8, n1) * 0.7 + smoothstep(0.55, 0.85, n2) * 0.22);
	col *= 1.0 - 0.65 * clamp(dirt, 0.0, 1.0); rough = mix(rough, 0.95, clamp(dirt, 0.0, 1.0));
	col *= v_nook;
	vec3 n0 = normalize(v_n), n = n0;
	if (e4.w > 0.0) n = bump(n0, v_pos, (1.0 - seam) * 0.006 + 0.007 * n2 + 0.012 * dot(col, vec3(0.33)), e4.w);
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(vec3(0.27)); }
	else {
		float up = n0.y < -0.5 ? 0.35 : 0.72 + 0.28 * n0.y;
		// The painted light has no direction; this lets edges show in it all the same.
		up *= clamp(1.0 + dot(n - n0, normalize(vec3(-0.5, 0.35, -0.6))) * 1.3, 0.55, 1.4);
		vec3 lit = dim + lamp * v_own.x * up;
		vec2 q = v_pos.xz - beam.xy;
		lit += vec3(1.0, 0.95, 0.8) * beam.z / (1.0 + dot(q, q) * 0.03);
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		ALBEDO = to_output(col); ROUGHNESS = rough; SPECULAR = 0.4;
		EMISSION = to_output(a.a < 0.0 ? col * -a.a * 3.0 : col * lit);
	}
}
