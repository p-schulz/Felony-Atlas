shader_type canvas_item;
// Map pictures in the colours of the menu: on a dark ground streets are dark and houses light.
uniform vec4 ground : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform vec4 ink : source_color = vec4(0.9, 0.87, 0.8, 1.0);
uniform float dark = 1.0;

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	float k = pow(clamp((1.0 - l) * 1.15, 0.0, 1.0), 0.62);
	vec3 night = mix(ground.rgb, ink.rgb, k) + (c - l) * 0.42;
	COLOR = vec4(mix(mix(c, vec3(l), 0.35), night, dark), 1.0) * COLOR;
}
