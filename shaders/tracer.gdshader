shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() { ALBEDO = col.rgb; ALPHA = col.a * smoothstep(1.0, 0.2, abs(UV.x * 2.0 - 1.0)); }
