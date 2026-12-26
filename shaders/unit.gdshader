shader_type spatial;
render_mode specular_disabled;
// One MultiMesh per type, the whole animation is here: walk, breathing, aiming, recoil, wheels, drill.
// INSTANCE_CUSTOM: x walk phase, y how much it moves, z flash of a hit, w recoil.  COLOR: r aims, g works, b own number 0..1, a darkness of a wreck
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float hip = 0.9;        // legs are below, model units
uniform float swing = 0.55;     // 0 for wheels and drones
uniform float bounce = 0.05;
uniform float bright = 1.6;
uniform vec2 mid = vec2(0.0);   // x, z of the body axis
uniform vec3 gun_a = vec3(0.0); // where the gun is held
uniform vec3 gun_b = vec3(0.0); // the muzzle
uniform float gun_r = 0.0;      // how thick the gun with the hands is, 0: no gun
uniform float yaw = 0.0;        // turn that points the gun forward
uniform float pitch = 0.0;      // turn that makes the gun level
uniform float kick = 0.1;       // recoil of the gun, cells
uniform float rock = 0.03;      // recoil of the body
uniform float crouch = 0.08;
uniform vec4 wheels = vec4(0.0);// x: from which side they begin, y radius, z front axle, w rear axle
uniform float axle = 0.0;        // z of one more axle in the rear half, 0: none
uniform float drone = 0.0;
uniform float drill = 0.0;
uniform float fly = 0.0;        // leans into the flight
uniform float pair = 0.0;       // two guns, that far from the middle
varying float flash;
varying float dark;

mat2 rot(float a) { float s = sin(a); float c = cos(a); return mat2(vec2(c, s), vec2(-s, c)); }

void vertex() {
	float ph = INSTANCE_CUSTOM.x;
	float mv = INSTANCE_CUSTOM.y;
	float rec = INSTANCE_CUSTOM.w;
	float aim = COLOR.r;
	float work = COLOR.g;
	float me = COLOR.b * 40.0;
	flash = INSTANCE_CUSTOM.z;
	dark = COLOR.a;
	float t = TIME;
	vec3 v = VERTEX;
	float up = smoothstep(hip - 0.12, hip + 0.25, v.y);          // 0 legs, 1 body
	float gun = 0.0;
	if (gun_r > 0.0) {
		vec3 ab = gun_b - gun_a;
		vec3 v0 = v;
		if (pair > 0.0) v.x -= pair * sign(v.x);
		float k = clamp(dot(v - gun_a, ab) / dot(ab, ab), 0.0, 1.0);
		gun = smoothstep(gun_r * 1.7, gun_r * 0.8, distance(v, gun_a + ab * k)) * smoothstep(-0.05, 0.35, k);
		if (pitch != 0.0) {                                       // the gun rises to the level of the shoulder
			vec3 ax = normalize(cross(ab, vec3(0.0, 1.0, 0.0)));
			float a = pitch * aim * gun;
			vec3 q = v - gun_a;
			v = gun_a + q * cos(a) + cross(ax, q) * sin(a) + ax * dot(ax, q) * (1.0 - cos(a));
		}
		if (pair > 0.0) v = v0;
	}
	if (drill > 0.0) {
		float g = gun * (work + 0.25 * mv);
		v += vec3(sin(t * 61.0 + me), sin(t * 47.0 + me), sin(t * 53.0)) * 0.035 * g;
		v.z += sin(t * 9.0 + me) * 0.09 * gun * work;
		v.y -= up * work * (0.05 + 0.02 * sin(t * 9.0 + me));
	}
	if (swing > 0.0) {
		float side = clamp((v.x - mid.x) * 9.0, -1.0, 1.0);
		float leg = clamp((hip - v.y) / hip, 0.0, 1.0);
		float a = sin(ph) * swing * mv * side * smoothstep(0.0, 0.3, leg);
		float y = v.y - hip;
		if (y < 0.0) {
			v.z += sin(a) * -y;
			v.y += (1.0 - cos(a)) * -y + max(cos(ph) * side, 0.0) * 0.22 * hip * leg * mv;     // the leg that goes forward is lifted
		}
		float idle = (1.0 - mv) * (1.0 - aim) * (1.0 - work);
		float tw = up * (sin(ph) * 0.16 * mv + sin(t * 0.7 + me) * 0.16 * idle);              // shoulders against the legs; looks around
		v.xz = mid + rot(tw) * (v.xz - mid);
		v.y += up * sin(t * 2.1 + me) * 0.018 * (1.0 - mv);                                   // breathes
		v.x += up * sin(ph) * 0.045 * mv;
		v.z += max(v.y - hip, 0.0) * (0.13 * mv);                                             // leans forward
		v.y -= crouch * aim * mix(v.y, hip, step(hip, v.y));                                  // bent knees
	}
	if (yaw != 0.0) {
		float c = cos(yaw * aim); float s = sin(yaw * aim);
		vec2 q = v.xz - mid;
		v.xz = mid + vec2(q.x * c + q.y * s, -q.x * s + q.y * c);
		vec3 n = NORMAL;
		NORMAL = vec3(n.x * c + n.z * s, n.y, -n.x * s + n.z * c);
	}
	if (wheels.y > 0.0) {
		float zc = v.z > 0.0 ? wheels.z : wheels.w;
		if (axle != 0.0 && v.z < 0.0 && abs(v.z - axle) < abs(v.z - wheels.w)) { zc = axle; }
		vec2 q = vec2(v.z - zc, v.y - wheels.y);
		if (abs(v.x) > wheels.x && length(q) < wheels.y * 1.12) {
			q = rot(-ph) * q;
			v.z = zc + q.x; v.y = wheels.y + q.y;
		} else {                                                  // the body rocks on the springs
			v.y += (sin(ph * 0.9 + me) * 0.05 + sin(ph * 1.7 + v.z) * 0.03) * mv + v.z * (rec * 0.05 + mv * 0.02) + sin(t * 30.0) * 0.006;
			v.x += sin(ph * 0.6 + me) * 0.03 * mv * v.y;
		}
	}
	if (drone > 0.0) {
		vec2 q = vec2(v.z, v.y - 1.0);
		q = rot(-0.28 * mv - 0.05 * sin(t * 1.7 + me)) * q;
		v.z = q.x; v.y = q.y + 1.0;
		float arm = smoothstep(0.85, 0.3, v.y);
		v.z += arm * (sin(t * 2.6 + me) * 0.05 + sin(t * 13.0 + me) * 0.12 * work);
		v.y += arm * abs(sin(t * 6.5 + me)) * -0.12 * work;
	}
	if (fly > 0.0) {
		v.yz = rot(0.17 * mv * fly) * v.yz;
		v.xy = rot(sin(t * 1.3 + me) * 0.06 * fly) * v.xy;
	}
	v.z -= rec * (kick * gun + rock * (0.4 + up));
	v.y += rec * rock * 0.6 * up;
	v.y += abs(cos(ph)) * bounce * mv;
	VERTEX = v;
}

void fragment() {
	vec3 c = pow(texture(tex, UV).rgb, vec3(0.82)) * bright;
	c = mix(c, vec3(0.05, 0.035, 0.03), dark * 0.8);
	ALBEDO = c;
	EMISSION = c * 0.10 + vec3(1.0, 0.72, 0.5) * flash * 0.22;
	ROUGHNESS = 0.8;
}
