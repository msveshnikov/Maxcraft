shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.4, 1.0, 0.5, 0.6);
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	ALBEDO = tint.rgb * (0.45 + 1.6 * dot(c, vec3(0.33)));
	ALPHA = tint.a;
}
