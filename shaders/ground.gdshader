shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/fog.gdshaderinc"
// Painted ground + small detail, darkened by the fog of war.
uniform sampler2D ground : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
varying vec2 cell;

void vertex() { cell = VERTEX.xz; }

void fragment() {
	vec3 c = texture(ground, cell / size).rgb;
	float d = texture(detail, cell * 0.18).r * 0.6 + texture(detail, cell * 0.043).r * 0.4;
	float light = 0.0;                       // four soft taps hide the cells of the fog
	light += fog_light(cell + vec2(0.55, 0.2), 0.10, 0.48);
	light += fog_light(cell + vec2(-0.55, -0.2), 0.10, 0.48);
	light += fog_light(cell + vec2(-0.2, 0.55), 0.10, 0.48);
	light += fog_light(cell + vec2(0.2, -0.55), 0.10, 0.48);
	light *= 0.25;
	c = mix(vec3(dot(c, vec3(0.35, 0.5, 0.15))), c, 0.80);      // calmer than the painting, units stand out
	ALBEDO = c * vec3(0.60, 0.62, 0.66) * (0.62 + 0.76 * d) * light;
	ROUGHNESS = 1.0;
}
