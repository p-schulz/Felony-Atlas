// The map in the colours of the menu: as it is, muted, or ink on paper.
shader_type canvas_item;
render_mode unshaded;
uniform float colour = 1.0;        // 0: grey
uniform float light = 1.0;
uniform float paper = 0.0;         // 1: what was dark becomes light
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec3 g = mix(vec3(dot(c.rgb, vec3(0.299, 0.587, 0.114))), c.rgb, colour);
	vec3 p = vec3(0.957, 0.949, 0.929) * (1.0 - 0.85 * smoothstep(0.12, 0.95, g));
	COLOR = vec4(mix(g * light, p, paper), c.a);
}
