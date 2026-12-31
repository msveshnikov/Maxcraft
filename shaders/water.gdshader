shader_type spatial;
// The water of the campaign: one flat sheet over the map. Small waves out of a noise picture, calmer far away.
render_mode cull_disabled, shadows_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.035, 0.13, 0.19);
uniform vec3 sky : source_color = vec3(0.86, 0.60, 0.42);
uniform float clear = 0.86;
varying vec2 at;
float wave(vec2 p) {
	return texture(noise, vec2(p.x * 0.10, p.y * 0.21) + TIME * vec2(0.013, 0.019)).r + texture(noise, vec2(p.x * 0.23, p.y * 0.47) - TIME * vec2(0.021, 0.027)).r * 0.6;
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	float far = clamp(-VERTEX.z / 110.0, 0.0, 1.0);
	float h = wave(at);
	vec2 d = vec2(wave(at + vec2(0.35, 0.0)) - h, wave(at + vec2(0.0, 0.35)) - h);
	vec3 n = normalize(vec3(-d.x * mix(1.5, 0.35, far), 1.0, -d.y * mix(1.5, 0.35, far)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep, sky * 0.8, clamp(f * 0.75, 0.0, 0.7));
	ROUGHNESS = 0.16;
	SPECULAR = 0.7;
	ALPHA = clear;
}
