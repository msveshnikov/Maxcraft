shader_type canvas_item;
// Flying dust over the whole screen while a storm goes on
uniform float k = 0.0;
uniform vec2 look = vec2(0.0);
uniform sampler2D noise : repeat_enable, filter_linear;
void fragment() {
	vec2 p = UV * vec2(1.6, 0.9) + look;
	float a = texture(noise, p * vec2(0.55, 1.5) + vec2(-TIME * 0.42, TIME * 0.05)).r;
	float b = texture(noise, p * vec2(1.3, 3.1) + vec2(-TIME * 0.95, -TIME * 0.09)).r;
	float d = smoothstep(0.35, 0.85, a * 0.65 + b * 0.45);
	float edge = smoothstep(0.25, 0.85, distance(UV, vec2(0.5)));
	COLOR = vec4(mix(vec3(0.62, 0.30, 0.17), vec3(0.86, 0.50, 0.30), b), k * (0.16 + 0.42 * d + 0.18 * edge));
}
