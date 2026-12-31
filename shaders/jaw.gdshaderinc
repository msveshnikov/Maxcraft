// How a talking face moves. COLOR: red goes with the lower jaw, green with the upper lip, blue with the corners of the mouth.
// open: 0..1; wide: -1 "oo", 1 "ee".
uniform float open = 0.0;
uniform float wide = 0.0;
vec3 jaw(vec3 p, vec4 c) {
	p.y += open * (c.g * 0.0045 - c.r * 0.027);
	p.z += -open * c.r * 0.007 - min(wide, 0.0) * c.b * 0.009 * (0.4 + 0.6 * max(c.r, c.g));
	p.x += sign(p.x) * smoothstep(0.0, 0.05, abs(p.x)) * wide * c.b * 0.0075;
	return p;
}
