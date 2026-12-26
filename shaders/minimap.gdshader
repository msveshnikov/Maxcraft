shader_type canvas_item;
uniform sampler2D fog_b : filter_linear;
uniform sampler2D fog_known : filter_linear;
void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float now = texture(fog_b, UV).r;
	float ever = max(texture(fog_known, UV).r, now);
	COLOR = vec4(c * mix(0.10, mix(0.42, 1.05, now), ever), 1.0);
}
