shader_type canvas_item;
// For eyes that see fewer colours: what they cannot tell apart is moved to where they can. Over the whole
// picture, menus and map included. kind 1 protan, 2 deutan, 3 tritan. Matrices: Machado et al. 2009, severity 1.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform int kind = 0;
uniform float much = 1.0;
const mat3 P = mat3(vec3(0.152286, 0.114503, -0.003882), vec3(1.052583, 0.786281, -0.048116), vec3(-0.204868, 0.099216, 1.051998));
const mat3 D = mat3(vec3(0.367322, 0.280085, -0.011820), vec3(0.860646, 0.672501, 0.042940), vec3(-0.227968, 0.047413, 0.968881));
const mat3 T = mat3(vec3(1.255528, -0.078411, 0.004733), vec3(-0.076749, 0.930809, 0.691367), vec3(-0.178779, 0.147602, 0.303900));
void fragment() {
	vec3 c = pow(texture(screen, SCREEN_UV).rgb, vec3(2.2));
	vec3 seen = (kind == 1 ? P : kind == 2 ? D : T) * c;
	vec3 lost = c - seen;
	vec3 to = kind == 3 ? vec3(lost.r + 0.7 * lost.b, lost.g + 0.7 * lost.b, 0.0) : vec3(0.0, 0.7 * lost.r + lost.g, 0.7 * lost.r + lost.b);
	COLOR = vec4(pow(clamp(c + to * much, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
}
