shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Flat marks on the ground. INSTANCE_CUSTOM.x: 0 ring, 1 square frame, 2 filled soft disc, 3 cross; y: thickness; z: phase
varying vec4 col;
varying vec3 kind;
void vertex() { col = COLOR; kind = INSTANCE_CUSTOM.xyz; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (kind.x < 0.5) { float r = length(p); a = smoothstep(1.0, 0.96, r) * smoothstep(1.0 - kind.y - 0.05, 1.0 - kind.y, r); }
	else if (kind.x < 1.5) { vec2 q = abs(p); float r = max(q.x, q.y); float corner = step(0.55, min(q.x, q.y)); a = step(r, 0.995) * step(1.0 - kind.y, r) * max(corner, 0.35); }
	else if (kind.x < 2.5) { a = smoothstep(1.0, 0.0, length(p)); }
	else { vec2 q = abs(vec2(p.x + p.y, p.x - p.y)); a = step(min(q.x, q.y), kind.y) * step(max(q.x, q.y), 0.95); }
	ALBEDO = col.rgb;
	ALPHA = a * col.a;
}
