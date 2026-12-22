// People: a row of the part's texture per style (INSTANCE_CUSTOM.x); its alpha says where the
// clothing or skin colour of the instance applies.
shader_type spatial;
render_mode diffuse_lambert, ambient_light_disabled;
#include "light.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap, repeat_disable;
uniform float rough = 0.9;
void vertex() { UV.y = (UV.y + INSTANCE_CUSTOM.x) / 8.0; }
void fragment() {
	if (lx_semantic > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = to_output(COLOR.rgb); }
	else {
		vec4 t = texture(map, UV);
		t.rgb = to_linear(t.rgb);
		vec3 albedo = mix(t.rgb, t.rgb * COLOR.rgb, t.a);
		ALBEDO = to_output(albedo);
		ROUGHNESS = rough;
		EMISSION = to_output(albedo * hemisphere(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz)));
	}
}
