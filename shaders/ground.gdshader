shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/fog.gdshaderinc"
// Ground from painted tiles: plain soil, dunes, dry clay, basalt gravel, frost, and canyon rock on the slopes.
// splat: r dunes, g clay, b above a half basalt and below a half frost. tint: light and colour painted over the tiles.
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D tint : filter_linear_mipmap, repeat_disable;
uniform sampler2D t_soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_clay : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_basalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_frost : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_cliff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_lava : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 mood = vec3(0.72, 0.62, 0.58);        // red ground is deeper and redder than the tiles
uniform vec3 stone = vec3(1.22, 1.12, 1.12);
uniform bool molten = false;                       // rivers of lava, where the splat has no alpha
varying vec3 at;
varying vec3 up;

void vertex() { at = VERTEX; up = NORMAL; }

// the stones and cracks of the upper layer come through first, so the border is not a soft smear
float over(float w, vec3 c, float dark_first) {
	float l = dot(c, vec3(0.33));
	return smoothstep(0.35, 0.65, w + (mix(l, 1.0 - l, dark_first) - 0.6) * 0.5 * step(0.01, w) * step(w, 0.99));
}

void fragment() {
	vec2 cell = at.xz;
	vec3 s = texture(splat, cell / size).rgb;
	vec3 t = texture(tint, cell / size).rgb * 1.7 * mood;
	vec3 n = normalize(up);
	float slope = 1.0 - n.y;
	vec3 c = mix(texture(t_soil, cell * 0.105).rgb, texture(t_soil, cell.yx * vec2(0.047, -0.047) + 0.3).rgb, 0.4);
	float wall = smoothstep(0.16, 0.34, slope + (dot(c, vec3(0.33)) - 0.4) * 0.12);
	if (wall < 0.99) {
		if (s.r > 0.01) { vec3 k = texture(t_sand, cell * 0.085).rgb; c = mix(c, k * 1.05, over(s.r, k, 0.0)); }
		if (s.g > 0.01) { vec3 k = texture(t_clay, cell * 0.12).rgb; c = mix(c, k, over(s.g, k, 1.0)); }
		if (s.b > 0.52) { vec3 k = texture(t_basalt, cell * 0.13).rgb; c = mix(c, k * vec3(1.05, 1.22, 1.36), over(s.b * 2.0 - 1.0, k, 1.0)); }
		if (s.b < 0.48) { vec3 k = texture(t_frost, cell * 0.075).rgb; c = mix(c, mix(k, vec3(0.62, 0.78, 0.98), 0.3) * vec3(1.10, 1.24, 1.36), over(1.0 - s.b * 2.0, k, 0.0)); }
	}
	if (wall > 0.01) {                       // canyon rock from two sides
		vec2 a = pow(abs(n.xz), vec2(4.0));
		float side = a.x / (a.x + a.y + 1e-5);
		vec2 v = vec2(0.13, -0.16);
		vec3 r = texture(t_cliff, vec2(cell.x, at.y) * v).rgb * (1.0 - side) + texture(t_cliff, vec2(cell.y + 3.7, at.y) * v).rgb * side;
		c = mix(c, r * stone, wall);
	}
	float light = 0.0;                       // four soft taps hide the cells of the fog
	light += fog_light(cell + vec2(0.55, 0.2), 0.10, 0.48);
	light += fog_light(cell + vec2(-0.55, -0.2), 0.10, 0.48);
	light += fog_light(cell + vec2(-0.2, 0.55), 0.10, 0.48);
	light += fog_light(cell + vec2(0.2, -0.55), 0.10, 0.48);
	light *= 0.25;
	c *= t;
	c = mix(vec3(dot(c, vec3(0.35, 0.5, 0.15))), c, 0.84);      // calmer than the painting, units stand out
	if (molten) {
		float lv = 1.0 - texture(splat, cell / size).a;
		if (lv > 0.02) {                       // crust floats on the melt, the melt breathes
			vec2 f = cell * 0.10 + vec2(TIME * 0.010, TIME * 0.006);
			float k = dot(texture(t_lava, f).rgb, vec3(0.4, 0.4, 0.2)) + 0.5 * dot(texture(t_lava, cell.yx * 0.043 - TIME * 0.004).rgb, vec3(0.33));
			float hot = smoothstep(0.42, 0.24, k) * (0.8 + 0.2 * sin(TIME * 0.9 + cell.x * 0.35 + cell.y * 0.27));
			float bank = smoothstep(0.25, 0.75, lv + (k - 0.35) * 0.3);
			float rim = bank * (1.0 - smoothstep(0.75, 1.0, lv));
			vec3 melt = mix(vec3(0.20, 0.035, 0.01), vec3(1.35, 0.46, 0.07), clamp(hot + rim * 0.5, 0.0, 1.0));
			c = mix(c, vec3(0.03), bank);
			EMISSION = melt * bank * light;
		}
	}
	ALBEDO = c * light;
	ROUGHNESS = 1.0;
}
