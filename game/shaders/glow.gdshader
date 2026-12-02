// Unshaded emissive parts (neon, lane strips, windows at night, rings). Curved world.
shader_type spatial;
render_mode skip_vertex_transform, unshaded, cull_disabled;

#include "res://shaders/curve.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform float energy = 1.6;
uniform float pulse = 0.0;              // 0..1 pulse amount
uniform float pulse_speed = 2.0;
uniform float alpha_scale = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 w = bend((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}

void fragment() {
	float p = 1.0 - pulse * (0.5 + 0.5 * sin(TIME * pulse_speed));
	vec3 c = color.rgb * tint.rgb * COLOR.rgb;
	ALBEDO = c * energy * p;
}
