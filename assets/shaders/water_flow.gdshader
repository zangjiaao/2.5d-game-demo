shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec3 emission_color : source_color = vec3(0.16, 0.56, 0.68);
uniform float emission_strength : hint_range(0.0, 2.0) = 0.24;
uniform vec2 scroll_speed = vec2(0.08, 0.02);
uniform vec2 uv_scale = vec2(0.34, 0.34);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.22;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.14;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.50;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 base_uv = world_pos.xz * uv_scale;
	vec2 uv1 = base_uv + scroll_speed * TIME;
	vec2 uv2 = base_uv * 1.15 - scroll_speed * 0.65 * TIME + vec2(0.37, 0.21);
	vec3 c1 = texture(albedo_tex, uv1).rgb;
	vec3 c2 = texture(albedo_tex, uv2).rgb;
	ALBEDO = mix(c1, c2, 0.35) * tint_color.rgb;
	vec3 n1 = texture(normal_tex, uv1).rgb;
	vec3 n2 = texture(normal_tex, uv2).rgb;
	NORMAL_MAP = mix(n1, n2, 0.45);
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	EMISSION = emission_color * emission_strength;
}
