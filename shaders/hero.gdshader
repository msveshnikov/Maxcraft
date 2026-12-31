shader_type spatial;
// A talking bust in the window of the radio.
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float bright = 1.0;
#include "jaw.gdshaderinc"
void vertex() { VERTEX = jaw(VERTEX, COLOR); }
void fragment() {
	ALBEDO = texture(tex, UV).rgb * bright;
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	if (UV.x < -0.5) {                                             // teeth, or the dark inside
		float gap = abs(fract(-UV.x * 0.5) - 0.5);
		ALBEDO = UV.y < 0.5 ? vec3(0.085, 0.018, 0.016) : vec3(0.62, 0.58, 0.52) * (0.75 + 0.25 * smoothstep(0.0, 0.09, gap)) * bright;
		SPECULAR = 0.1;
	} else if (!FRONT_FACING) ALBEDO *= 0.25;
}
