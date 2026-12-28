shader_type spatial;
render_mode depth_draw_opaque, cull_disabled;

// HD-2D Circular Screen-Space 4x4 Bayer Dithered Occlusion Shader
// - Preserves full Octopath II crisp pixel PBR (albedo, normal, roughness, emission, vertex AO, alpha scissor, foliage backlight)
// - When geometry sits strictly BETWEEN the camera and the player's chest (and above player's feet),
//   opens a pixel-art 4x4 Bayer dithered circular window around the player with zero alpha-sorting glitches!

global uniform vec4 hd2d_player_screen_depth; // xy = screen_uv, z = player view depth, w = active strength (0..1)
global uniform vec3 hd2d_player_world_pos;    // player foot world position (protects floor/steps below feet)

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);

uniform bool use_normal_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.50;

uniform bool use_roughness_tex = false;
uniform sampler2D roughness_tex : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float roughness_val = 0.88;
uniform float metallic_val = 0.0;
uniform float specular_val = 0.14;

uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float emission_energy = 0.0;

uniform bool use_vertex_color = true;
uniform bool use_alpha_scissor = false;
uniform float alpha_scissor_threshold = 0.55;
uniform bool use_nearest_only = false;
uniform bool use_backlight = false;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.44, 0.18);

// Circular Bayer Occlusion parameters (reference @ 1080p, auto-scaled to any viewport height!)
uniform bool occlusion_enabled = true;
uniform float inner_radius_1080p = 95.0;
uniform float outer_radius_1080p = 175.0;
uniform float center_opacity = 0.0;
uniform float depth_margin = 0.55;
uniform float dither_pixel_size = 1.0;

varying vec3 v_world_pos;

float bayer4x4(ivec2 p) {
	int idx = (p.y & 3) * 4 + (p.x & 3);
	const float m[16] = float[16](
		 0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
		12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
		 3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
		15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
	);
	return m[idx];
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = use_nearest_only ? textureLod(albedo_tex, UV, 0.0) : texture(albedo_tex, UV);
	if (use_alpha_scissor && tex.a < alpha_scissor_threshold) {
		discard;
	}

	// Screen-space circular 4x4 Bayer dithered occlusion cutout
	float active_str = hd2d_player_screen_depth.w;
	if (occlusion_enabled && active_str > 0.01) {
		float frag_depth = -VERTEX.z;
		float player_depth = hd2d_player_screen_depth.z;
		// Only dither pixels strictly IN FRONT of the player AND above the player's ground plane
		if (frag_depth < player_depth - depth_margin && v_world_pos.y > hd2d_player_world_pos.y + 0.08) {
			float res_scale = VIEWPORT_SIZE.y / 1080.0;
			vec2 delta_px = (SCREEN_UV - hd2d_player_screen_depth.xy) * VIEWPORT_SIZE;
			float dist_px = length(delta_px);
			float r_in = inner_radius_1080p * res_scale;
			float r_out = outer_radius_1080p * res_scale;
			if (dist_px < r_out) {
				float ring_t = smoothstep(r_in, r_out, dist_px);
				float target_opacity = mix(center_opacity, 1.0, ring_t);
				float opacity = mix(1.0, target_opacity, active_str);
				if (opacity <= 0.001) {
					discard;
				}
				ivec2 cell = ivec2(floor(FRAGCOORD.xy / max(1.0, dither_pixel_size)));
				float threshold = bayer4x4(cell);
				if (opacity <= threshold + 0.001) {
					discard;
				}
			}
		}
	}

	vec3 col = tex.rgb * albedo_color.rgb;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	ALBEDO = col;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	if (use_roughness_tex) {
		ROUGHNESS = max(roughness_val, texture(roughness_tex, UV).g);
	} else {
		ROUGHNESS = roughness_val;
	}
	METALLIC = metallic_val;
	SPECULAR = specular_val;

	if (use_emission_tex && emission_energy > 0.001) {
		EMISSION = texture(emission_tex, UV).rgb * emission_energy;
	}
	if (use_backlight) {
		BACKLIGHT = backlight_color;
	}
}
