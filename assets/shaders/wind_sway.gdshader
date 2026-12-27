shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.92, 0.32, 0.28, 1.0);
uniform float sway_speed = 2.4;
uniform float sway_strength = 0.06;
uniform float phase_offset = 0.0;

void vertex() {
	float sway = sin(TIME * sway_speed + VERTEX.x * 2.5 + phase_offset) * sway_strength;
	VERTEX.z += sway * (0.5 - UV.y);
}

void fragment() {
	// Crisp triangular festival pennant shape (wide top at UV.y=0, pointed tip at UV.y=1)
	float half_width = max(0.0, 1.0 - UV.y) * 0.5;
	if (abs(UV.x - 0.5) > half_width) {
		discard;
	}
	// Subtle vertical cloth shading so pennants feel woven rather than flat
	float shade = mix(1.06, 0.86, UV.y);
	ALBEDO = albedo_color.rgb * shade;
	ROUGHNESS = 0.86;
}
