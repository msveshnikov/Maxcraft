shader_type spatial;
// The same bust as a huge picture of light over the map.
render_mode blend_add, unshaded, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.45, 0.8, 1.0);
uniform float power = 0.72;
#include "jaw.gdshaderinc"
varying float high;
void vertex() {
	high = VERTEX.y;
	VERTEX = jaw(VERTEX, COLOR);
	VERTEX.x += step(0.985, fract(sin(floor(TIME * 14.0) * 12.9 + floor(high * 24.0)) * 43758.5)) * 0.03;
}
void fragment() {
	float grey = UV.x < -0.5 ? (UV.y < 0.5 ? 0.0 : 0.4) : dot(texture(tex, UV).rgb, vec3(0.35, 0.5, 0.15));
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	float lines = 0.72 + 0.28 * sin(high * 260.0 - TIME * 5.0);
	float foot = smoothstep(0.0, 0.25, high);
	ALBEDO = tint * (grey * 1.35 + rim * 0.55) * lines * foot * power * (0.94 + 0.06 * sin(TIME * 31.0));
}
