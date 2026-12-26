shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Health bars turned to the camera. INSTANCE_CUSTOM: x share, y width in cells, z progress bar instead of health
varying vec3 k;
varying vec4 col;
void vertex() {
	k = INSTANCE_CUSTOM.xyz; col = COLOR;
	vec4 c = VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	POSITION = PROJECTION_MATRIX * (c + vec4(VERTEX.x * k.y, VERTEX.y * 0.24, 0.0, 0.0));
}
void fragment() {
	float edge = min(min(UV.x, 1.0 - UV.x) * k.y / 0.24, min(UV.y, 1.0 - UV.y));
	vec3 c = UV.x < k.x ? col.rgb * (0.75 + 0.5 * (1.0 - UV.y)) : vec3(0.10, 0.06, 0.05);
	ALBEDO = edge < 0.18 ? vec3(0.03, 0.02, 0.02) : c;
	ALPHA = 0.95;
}
