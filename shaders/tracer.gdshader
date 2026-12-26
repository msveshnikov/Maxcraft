shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// A flying bolt: white-hot head, coloured tail. INSTANCE_CUSTOM.x: 0 bolt, 1 even trail, 2 round charge
varying vec4 col;
varying float even;
void vertex() { col = COLOR; even = INSTANCE_CUSTOM.x; }
void fragment() {
	float x = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = even > 1.5 ? 1.0 : mix(pow(1.0 - UV.y, 1.3) * smoothstep(0.0, 0.10, UV.y), 1.0, even);
	float a = x * x * along;
	if (even > 1.5) { a = pow(max(1.0 - length(UV * 2.0 - 1.0), 0.0), 1.5); }
	ALBEDO = mix(col.rgb, vec3(1.0, 0.97, 0.9), smoothstep(0.42, 0.8, a) * (even > 0.5 && even < 1.5 ? 0.0 : 1.0)) * (1.0 + 0.8 * a);
	ALPHA = clamp(a * 1.8, 0.0, 1.0) * col.a;
}
