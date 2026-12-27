shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/fog.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float bright = 1.5;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);     // a: how much of the tint
uniform float dark = 1.0;                          // remembered buildings are dark
uniform float flash = 0.0;
uniform bool use_fog = false;                      // things of the map: hidden by the fog of war
uniform float glow = 0.1;
uniform float head_y = 99.0;                       // a turret turns only what is above
uniform float head = 0.0;
uniform float aim0 = 0.72;                         // where the barrels of the model look
uniform float kick = 0.0;                          // recoil along the barrels
uniform vec3 earth = vec3(1.0);                    // red stone and dust take the colour of our ground, metal does not
uniform float grey = 0.0;                          // how much of its own red the stone loses before that
uniform float lava = 0.0;                          // light of the hot orange parts
varying vec2 cell;
void vertex() {
	cell = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz;
	if (VERTEX.y > head_y) {
		float c = cos(head); float s = sin(head);
		VERTEX.xz = vec2(VERTEX.x * c + VERTEX.z * s, -VERTEX.x * s + VERTEX.z * c);
		NORMAL.xz = vec2(NORMAL.x * c + NORMAL.z * s, -NORMAL.x * s + NORMAL.z * c);
		float a = head - aim0;                     // the barrels of the model look 41 degrees aside
		VERTEX.xz -= vec2(sin(a), cos(a)) * kick;
	}
}
void fragment() {
	vec3 c = pow(texture(tex, UV).rgb, vec3(0.82)) * bright;
	float sat = (c.r - c.b) / max(c.r, 0.01);
	float hot = smoothstep(0.70, 0.86, sat) * smoothstep(0.55, 0.8, c.r) * step(0.01, lava);
	c = mix(c, vec3(dot(c, vec3(0.45, 0.4, 0.15))), grey * smoothstep(0.08, 0.25, sat) * (1.0 - hot));
	c *= mix(vec3(1.0), earth, smoothstep(0.08, 0.25, sat) * (1.0 - hot));
	c = mix(c, tint.rgb * (0.35 + dot(c, vec3(0.4))), tint.a);
	float l = dark;
	if (use_fog) {
		l *= fog_light(cell, 0.04, 0.46);
	}
	ALBEDO = c * l;
	EMISSION = c * (glow + hot * lava) * l + vec3(1.0, 0.8, 0.6) * flash * 0.16;
	ROUGHNESS = 0.8;
}
