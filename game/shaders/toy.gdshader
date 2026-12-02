// "Toy-box" uber shader (docs/MASTER_GAME_PLAN.md §9.3): vertex colour (rgb) with baked AO (alpha),
// a per-instance tint, a soft height gradient, wrap lighting, rim light, optional emission, curved world.
shader_type spatial;
render_mode skip_vertex_transform, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://shaders/curve.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);
uniform float use_vertex_color = 1.0;
uniform float ao_strength = 0.85;
uniform float gradient = 0.18;          // darker toward the bottom of each object (world height)
uniform float gradient_height = 6.0;
uniform float curve_scale = 1.0;        // 0 = not bent (far backdrop)
uniform float roughness_value = 0.75;
uniform float specular_value = 0.35;
uniform float rim_amount = 0.35;
uniform float rim_tint = 0.6;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float glow = 0.0;      // per-instance emission boost (pickups, flashes)

varying float v_height;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_height = w.y;
	w = mix(w, bend(w), curve_scale);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(NORMAL, 0.0))).xyz);
}

void fragment() {
	vec3 c = base_color.rgb * tint.rgb;
	float ao = 1.0;
	if (use_vertex_color > 0.5) {
		c *= COLOR.rgb;
		ao = mix(1.0, COLOR.a, ao_strength);
	}
	float g = clamp(v_height / gradient_height, 0.0, 1.0);
	c *= mix(1.0 - gradient, 1.0, g);
	ALBEDO = c * ao;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	RIM = rim_amount;
	RIM_TINT = rim_tint;
	EMISSION = emission_color.rgb * emission_energy + c * glow;
}
