// Couriers built in Blender (tools/blender/crew.py): skinned mesh whose UVs point into a 4x4 outfit palette
// (built per outfit by game/crew/character.gd), ray-traced ambient occlusion in UV2.x, palette alpha < 1 = glowing.
// Same lighting model as the toy shader so couriers sit in the world like everything else; curved world.
shader_type spatial;
render_mode skip_vertex_transform, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://shaders/curve.gdshaderinc"

uniform sampler2D palette : filter_nearest, repeat_disable;
uniform float ao_strength = 0.8;
uniform float curve_scale = 1.0;
uniform float roughness_value = 0.36;
uniform float specular_value = 0.55;
uniform float rim_amount = 0.6;
uniform float rim_tint = 0.25;
uniform float glow_energy = 1.6;
uniform float richness = 0.6;   // 0 = palette used raw like the toy world's vertex colours, 1 = true sRGB colours
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float glow = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w = mix(w, bend(w), curve_scale);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(NORMAL, 0.0))).xyz);
}

void fragment() {
	vec4 p = texture(palette, UV);
	vec3 lin = mix(pow((p.rgb + 0.055) / 1.055, vec3(2.4)), p.rgb / 12.92, vec3(lessThan(p.rgb, vec3(0.04045))));
	vec3 c = mix(p.rgb, lin, richness) * tint.rgb;
	float ao = mix(1.0, UV2.x, ao_strength);
	ALBEDO = c * ao;
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	RIM = rim_amount;
	RIM_TINT = rim_tint;
	EMISSION = c * ((1.0 - p.a) * glow_energy + glow);
}
