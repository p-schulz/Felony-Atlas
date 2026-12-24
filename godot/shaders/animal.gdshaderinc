// How animals move their legs, wings and heads.
void walk(inout vec3 v, vec2 uv, vec4 custom) {
	float gait = custom.x, swing = custom.y, wings = custom.z, down = custom.w;
	if (uv.x > 1.5) {
		float s = sign(v.z);
		bool fly = wings > 0.01;
		float a = fly ? sin(gait * 28.0) * 0.9 : -1.3, z = (abs(v.z) - 0.04) * (fly ? 1.0 : 0.4);
		v.y += z * sin(a); v.z = s * (0.055 + z * cos(a));
	} else if (uv.x > 0.01) {
		float a = sin(gait * 6.2832 + uv.x * 6.2832) * swing, y = v.y - uv.y;
		v.x -= y * sin(a); v.y = uv.y + y * cos(a);
	} else if (uv.x < -0.5) v.y -= down * 0.8 * max(0.0, v.x);
}
