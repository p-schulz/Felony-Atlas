// Instances stretched along their axes. The engine turns normals with the same matrix as points,
// which is wrong for them; divided by the squared stretch they come out right.
vec3 stretch_of(mat4 m) { return max(vec3(length(m[0].xyz), length(m[1].xyz), length(m[2].xyz)), vec3(1e-4)); }
vec3 unstretched(vec3 n, mat4 m) { vec3 s = stretch_of(m); return n / (s * s); }
// Boxes with round edges of the same width whatever their size (TrafficView.round_box): the
// corners of a unit cube, the normal says where on the rounding.
void round_box(inout vec3 v, inout vec3 n, mat4 m) {
	vec3 s = stretch_of(m);
	float least = min(s.x, min(s.y, s.z)), r = min(0.2, least * mix(0.42, 0.13, smoothstep(0.12, 0.6, least)));
	v += (n - sign(v)) * r / s;
	n /= s;
}
