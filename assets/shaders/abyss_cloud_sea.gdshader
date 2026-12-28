shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

// Soft, edge-free billowing Ghibli/Made-in-Abyss cloud-sea shader with soft depth-fade against cliffs/pillars!
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec4 crest_color : source_color = vec4(0.96, 0.90, 0.80, 1.0);
uniform vec4 valley_color : source_color = vec4(0.32, 0.44, 0.54, 1.0);
uniform float cloud_opacity = 0.65;
uniform float cloud_scale = 5.4;
uniform float drift_speed = 0.042;
uniform float phase_offset = 0.0;
uniform float edge_fade_start = 0.34;
uniform float depth_softness = 4.2;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = p * 2.04 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

float linear_depth(float d, vec2 uv, mat4 inv_proj) {
	if (d <= 0.00001) {
		return 250.0;
	}
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 centered = (UV - 0.5) * 2.0;
	float r = length(centered);
	float radial = 1.0 - smoothstep(edge_fade_start, 0.98, r);

	// Soft-particle depth fade so cloud sea melts organically into cliff walls with ZERO hard intersection line!
	float scene_z = linear_depth(textureLod(depth_texture, SCREEN_UV, 0.0).r, SCREEN_UV, INV_PROJECTION_MATRIX);
	float frag_z = -VERTEX.z;
	float soft_depth = smoothstep(0.0, depth_softness, scene_z - frag_z);

	float t = TIME * drift_speed + phase_offset;
	vec2 p1 = UV * cloud_scale + vec2(t * 0.65, t * 0.28);
	vec2 p2 = UV * (cloud_scale * 1.85) + vec2(-t * 0.42, t * 0.51);
	float n1 = fbm(p1);
	float n2 = fbm(p2 + vec2(n1 * 0.85, -n1 * 0.55));
	float raw = n1 * 0.54 + n2 * 0.46;
	// Sculpted billowy cloud puffs (distinct sunlit tops & cool misty valleys!)
	float puffs = smoothstep(0.32, 0.78, raw);
	float wispy_base = smoothstep(0.18, 0.68, raw);

	vec3 col = mix(valley_color.rgb, crest_color.rgb, puffs);
	float alpha = radial * soft_depth * mix(0.18, 1.0, wispy_base) * cloud_opacity;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.95);
}
