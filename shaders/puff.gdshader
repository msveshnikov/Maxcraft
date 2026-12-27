shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Smoke, dust, sparks and flashes, turned to the camera. COLOR.a fades. INSTANCE_CUSTOM: x size, y 0 smoke 1 light 2 star of a muzzle 3 ring, z turn
varying vec4 col;
varying float kind;
void vertex() {
	col = COLOR; kind = INSTANCE_CUSTOM.y;
	float s = sin(INSTANCE_CUSTOM.z); float c = cos(INSTANCE_CUSTOM.z);
	vec2 v = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xy * INSTANCE_CUSTOM.x;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0) + vec4(v, 0.0, 0.0));
	if (fract(kind) > 0.1) { POSITION.z = POSITION.w * 0.999; }      // the flashes of the trailer: over everything
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = 0.5 + 0.5 * sin(p.x * 7.0 + sin(p.y * 5.0) * 2.0) * sin(p.y * 6.0);
	float a = kind > 0.5 ? pow(max(1.0 - r, 0.0), 1.4) * 1.6 : smoothstep(1.0, 0.25, r + n * 0.25);
	if (kind > 2.5) { a = smoothstep(0.22, 0.0, abs(r - 0.78)); }
	else if (kind > 1.5) { float w = pow(abs(cos(atan(p.y, p.x) * 2.5)), 5.0); a = pow(max(1.0 - r / (0.32 + 0.68 * w), 0.0), 0.8) * 2.0; }
	ALBEDO = col.rgb * (kind > 0.5 ? 1.0 + 1.5 * pow(max(1.0 - r, 0.0), 3.0) : 0.85 + 0.3 * n);
	ALPHA = clamp(a * col.a, 0.0, 1.0);
}
