shader_type spatial;
render_mode depth_draw_opaque, cull_back;

// Unified Dual-Floor HD-2D Interior Architecture Shader (Scheme C):
// 1. Crisp 40 px/m NEAREST_WITH_MIPMAPS_ANISOTROPIC textures + baked Vertex-Color AO.
// 2. Smooth 4x4 Bayer dithered dynamic floor reveal/hide (`floor_opacity` in 0..1),
//    controlled cleanly by FloorVisibilityController as the player climbs/descends stairs!
// 3. Optional Scheme D circular Bayer player-occlusion cutout for interior partition walls.
// 4. Exterior rain wetness darkening + specular sheen on the 2F East Wooden Balcony!
// 5. Full shadow-pass guard so Bayer discards never corrupt cast shadows.

#include "res://assets/shaders/hd2d_bayer_occlusion_common.gdshaderinc"

global uniform vec4 hd2d_rain_params;

uniform float floor_opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool is_exterior_surface = false;

uniform bool use_albedo_tex = true;
uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);

uniform bool use_normal_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 0.45;

uniform bool use_roughness_tex = false;
uniform sampler2D roughness_tex : hint_default_white, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform float roughness_val = 0.84;
uniform float metallic_val = 0.0;
uniform float specular_val = 0.16;

uniform bool use_emission = false;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 emission_color : source_color = vec4(1.0, 0.80, 0.46, 1.0);
uniform float emission_energy = 0.0;

uniform bool use_vertex_color = true;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 1. Dynamic multi-floor 4x4 Bayer dither fade (screen-aligned, zero per-mesh jitter)
	if (floor_opacity < 0.999) {
		if (floor_opacity <= 0.005) {
			discard;
		}
		ivec2 cell = ivec2(floor(FRAGCOORD.xy));
		float thresh = hd2d_bayer4x4(cell);
		if (floor_opacity <= thresh + 0.001) {
			discard;
		}
	}

	// 2. Optional Scheme D circular player occlusion cutout (for 2F interior partition walls)
	hd2d_apply_occlusion_clip(VERTEX, v_world_pos, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD, PROJECTION_MATRIX, INV_VIEW_MATRIX);

	vec3 col = albedo_color.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, UV).rgb;
	}
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}

	float wetness = is_exterior_surface ? clamp(hd2d_rain_params.y, 0.0, 1.0) : 0.0;
	col *= mix(vec3(1.0), vec3(0.76, 0.78, 0.86), wetness * (use_emission ? 0.0 : 1.0));
	ALBEDO = col;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	float base_r = use_roughness_tex ? max(roughness_val, texture(roughness_tex, UV).g) : roughness_val;
	ROUGHNESS = mix(base_r, max(0.24, base_r * 0.46), wetness * (use_emission ? 0.0 : 1.0));
	METALLIC = metallic_val;
	SPECULAR = mix(specular_val, 0.46, wetness * (use_emission ? 0.0 : 1.0));

	if (use_emission && emission_energy > 0.001) {
		if (use_emission_tex) {
			EMISSION = texture(emission_tex, UV).rgb * emission_energy * emission_color.rgb;
		} else {
			EMISSION = emission_color.rgb * emission_energy;
		}
	}
}
