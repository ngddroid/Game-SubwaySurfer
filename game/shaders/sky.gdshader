// Sky dome that follows the camera: vertical gradient, sun disc and glow, two drifting cloud bands.
shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, depth_draw_never, shadows_disabled;

uniform vec4 top_color : source_color = vec4(0.24, 0.55, 0.97, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.75, 0.91, 1.0, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.12, 0.55, 0.75, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform vec3 sun_dir = vec3(0.3, 0.35, -1.0);
uniform float sun_size = 0.035;
uniform vec4 cloud_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float cloud_amount = 0.55;
uniform sampler2D cloud_noise : repeat_enable, filter_linear;
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform vec4 aurora_color : source_color = vec4(0.3, 1.0, 0.6, 1.0);

varying vec3 dir;

void vertex() {
	dir = normalize(VERTEX);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec3 d = normalize(dir);
	float h = d.y;
	vec3 c = h > 0.0 ? mix(horizon_color.rgb, top_color.rgb, pow(clamp(h, 0.0, 1.0), 0.55))
	                 : mix(horizon_color.rgb, bottom_color.rgb, clamp(-h * 3.0, 0.0, 1.0));
	vec3 sd = normalize(sun_dir);
	float sdot = max(dot(d, sd), 0.0);
	c += sun_color.rgb * (smoothstep(1.0 - sun_size, 1.0 - sun_size * 0.6, sdot) * 1.2 + pow(sdot, 24.0) * 0.35);
	// clouds on two bands near the horizon
	vec2 uv = vec2(atan(d.x, -d.z) / 6.2831, h);
	float band = smoothstep(-0.02, 0.08, h) * (1.0 - smoothstep(0.18, 0.45, h));
	float n1 = texture(cloud_noise, vec2(uv.x * 3.0 + TIME * 0.004, uv.y * 4.0)).r;
	float n2 = texture(cloud_noise, vec2(uv.x * 6.0 - TIME * 0.007, uv.y * 7.0 + 0.3)).r;
	float cl = smoothstep(0.55 - cloud_amount * 0.3, 0.85, n1 * 0.6 + n2 * 0.5) * band;
	c = mix(c, cloud_color.rgb, cl * 0.85);
	if (stars > 0.0) {
		vec2 g = floor(uv * vec2(900.0, 300.0));
		float st = step(0.997, hash(g)) * smoothstep(0.05, 0.4, h);
		c += vec3(st) * stars * (0.6 + 0.4 * sin(TIME * 3.0 + hash(g) * 30.0));
	}
	if (aurora > 0.0) {
		float a = sin(uv.x * 18.0 + TIME * 0.3 + sin(uv.x * 7.0) * 2.0) * 0.5 + 0.5;
		float ab = smoothstep(0.12, 0.3, h) * (1.0 - smoothstep(0.3, 0.6, h));
		c += aurora_color.rgb * a * ab * aurora;
	}
	ALBEDO = c;
}
