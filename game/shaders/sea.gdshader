// Stylised sea / cloud floor far below the track: depth tint, moving sparkle, fades into the horizon fog colour.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec4 deep : source_color = vec4(0.05, 0.4, 0.6, 1.0);
uniform vec4 shallow : source_color = vec4(0.3, 0.85, 0.95, 1.0);
uniform vec4 horizon : source_color = vec4(0.8, 0.93, 1.0, 1.0);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = wpos.xz * 0.06;
	float w1 = sin(p.x * 1.7 + TIME * 0.6) * sin(p.y * 1.3 - TIME * 0.4);
	float w2 = sin(p.x * 3.1 - TIME * 0.9 + p.y * 2.2);
	vec3 c = mix(deep.rgb, shallow.rgb, 0.5 + 0.25 * w1 + 0.15 * w2);
	vec2 g = floor(wpos.xz * 0.35 + vec2(TIME * 0.3, 0.0));
	float sp = step(0.985, hash(g)) * (0.5 + 0.5 * sin(TIME * 6.0 + hash(g) * 40.0));
	c += vec3(sp) * 0.6;
	float dist = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	c = mix(c, horizon.rgb, smoothstep(120.0, 520.0, dist));
	ALBEDO = c;
}
