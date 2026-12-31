shader_type spatial;
// The shield over a building: light on the edge and rings that run down.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float power = 1.0;
varying float up;
void vertex() { up = VERTEX.y; }
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.5);
	float ring = smoothstep(0.92, 1.0, sin(up * 3.0 + TIME * 2.2));
	ALBEDO = mix(vec3(1.0, 0.25, 0.12), vec3(0.35, 0.75, 1.0), power);
	ALPHA = clamp(rim * 0.55 + ring * 0.18 + 0.05, 0.0, 0.7) * (0.75 + 0.25 * sin(TIME * (9.0 - power * 7.0)));
}
