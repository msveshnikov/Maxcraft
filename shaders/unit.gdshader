shader_type spatial;
render_mode specular_disabled;
// One MultiMesh per type. INSTANCE_CUSTOM: x walk phase, y how much it moves, z flash of a hit, w lifted (drone) time.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float hip = 0.9;        // legs are below, model units
uniform float swing = 0.55;     // 0 for wheels and drones
uniform float bounce = 0.05;
uniform float bright = 1.6;
varying float flash;

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float mv = INSTANCE_CUSTOM.y;
	if (swing > 0.0) {
		float leg = clamp((hip - VERTEX.y) / max(hip, 0.01), 0.0, 1.0);
		float a = sin(ph) * swing * mv * sign(VERTEX.x) * smoothstep(0.0, 0.25, leg);
		float y = VERTEX.y - hip;
		float z = VERTEX.z;
		VERTEX.z = z + sin(a) * -y * step(VERTEX.y, hip);
		VERTEX.y += (1.0 - cos(a)) * -y * step(VERTEX.y, hip);
		float up = 1.0 - leg;
		VERTEX.x += sin(ph) * 0.03 * mv * up;
	}
	VERTEX.y += abs(cos(ph)) * bounce * mv;
	flash = INSTANCE_CUSTOM.z;
}

void fragment() {
	vec3 c = pow(texture(tex, UV).rgb, vec3(0.82)) * bright;
	ALBEDO = c;
	EMISSION = mix(c * 0.10, vec3(1.0, 0.85, 0.7), flash * 0.6);
	ROUGHNESS = 0.8;
}
