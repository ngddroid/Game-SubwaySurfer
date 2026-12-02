// Spinning collectible (MultiMesh): spins around its own Y, bobs, curved world, golden rim.
shader_type spatial;
render_mode skip_vertex_transform, specular_schlick_ggx;

#include "res://shaders/curve.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.78, 0.18, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.55, 0.08, 1.0);
uniform float spin = 3.2;
uniform float emission_energy = 0.35;

void vertex() {
	float a = TIME * spin + float(INSTANCE_ID) * 0.55;
	float s = sin(a);
	float c = cos(a);
	vec3 v = vec3(VERTEX.x * c - VERTEX.z * s, VERTEX.y, VERTEX.x * s + VERTEX.z * c);
	vec3 n = vec3(NORMAL.x * c - NORMAL.z * s, NORMAL.y, NORMAL.x * s + NORMAL.z * c);
	vec3 w = bend((MODEL_MATRIX * vec4(v, 1.0)).xyz);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(n, 0.0))).xyz);
}

void fragment() {
	float face = abs(dot(NORMAL, VIEW));
	vec3 col = mix(edge.rgb, color.rgb, smoothstep(0.2, 0.9, COLOR.r));
	ALBEDO = col;
	METALLIC = 0.6;
	ROUGHNESS = 0.28;
	RIM = 0.6;
	RIM_TINT = 0.2;
	EMISSION = col * emission_energy;
}
