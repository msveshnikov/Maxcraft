shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "res://shaders/fog.gdshaderinc"
varying vec2 cell;
void vertex() { cell = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) + 0.09 * sin(atan(p.y, p.x) * 5.0 + 1.0) + 0.05 * sin(atan(p.y, p.x) * 11.0);
	float crack = abs(sin(p.x * 6.0 + sin(p.y * 5.0) * 1.5) * sin(p.y * 5.0 + sin(p.x * 4.0)));
	float hot = smoothstep(0.55, 0.05, r) + smoothstep(0.22, 0.0, crack) * smoothstep(0.95, 0.45, r);
	hot *= 0.85 + 0.15 * sin(TIME * 2.0 + cell.x);
	float l = fog_light(cell, 0.0, 0.35);
	ALBEDO = mix(vec3(0.75, 0.16, 0.03), vec3(1.0, 0.72, 0.25), clamp(hot * 1.2 - 0.3, 0.0, 1.0)) * l;
	ALPHA = clamp(hot, 0.0, 1.0) * smoothstep(1.0, 0.7, r) * mix(1.0, l, 0.5);
}
