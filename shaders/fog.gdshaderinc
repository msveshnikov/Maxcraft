uniform sampler2D fog_a : filter_linear, repeat_disable;   // seen now, a moment ago
uniform sampler2D fog_b : filter_linear, repeat_disable;   // seen now
uniform sampler2D fog_known : filter_linear, repeat_disable;
uniform float fog_k = 1.0;
uniform float size = 120.0;
float fog_light(vec2 cell, float unseen, float known) {
	float now = mix(texture(fog_a, cell / size).r, texture(fog_b, cell / size).r, fog_k);
	float ever = max(texture(fog_known, cell / size).r, now);
	return mix(unseen, mix(known, 1.0, smoothstep(0.0, 1.0, now)), smoothstep(0.0, 1.0, ever));
}
