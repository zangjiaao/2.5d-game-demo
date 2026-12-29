shader_type spatial;
render_mode depth_draw_opaque, cull_back;

// Solid Architecture Occlusion Shader (cull_back!)
// Guarantees ZERO hollow interior backfaces when buildings, roofs, arches, beams, windows or signs are clipped!

#include "res://assets/shaders/hd2d_bayer_occlusion_common.gdshaderinc"

global uniform vec4 hd2d_wind_params;
global uniform vec4 hd2d_rain_params;

uniform bool use_albedo_tex = true;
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

uniform bool use_emission = false;
uniform bool use_emission_tex = false;
uniform sampler2D emission_tex : source_color, filter_nearest_mipmap_anisotropic, repeat_enable;
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.30, 1.0);
uniform float emission_energy = 0.0;

uniform bool use_vertex_color = true;
uniform float wind_bend_scale = 0.0; // 0.0 for buildings; >0 for tree trunks to flex gently with canopy!

varying vec3 v_world_pos;

void vertex() {
	if (wind_bend_scale > 0.001) {
		vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float weight = COLOR.r;
		vec2 wdir = hd2d_wind_params.xy;
		float wlen = length(wdir);
		wdir = (wlen > 0.001) ? (wdir / wlen) : vec2(1.0, 0.25);
		float wstr = hd2d_wind_params.z;
		float wspd = hd2d_wind_params.w;
		float gust_amp = hd2d_rain_params.z;
		float wetness = hd2d_rain_params.y;

		// 1. Traveling spatial gust wave (100% lockstep with hd2d_bayer_occlusion_foliage.gdshader!)
		float along = dot(wpos.xz, wdir);
		float cross_p = dot(wpos.xz, vec2(-wdir.y, wdir.x));
		float gust_wave = sin(TIME * wspd * 0.58 - along * 0.22 + sin(cross_p * 0.15) * 0.6) * 0.5 + 0.5;
		float gust = gust_wave * gust_wave * gust_amp;

		// 2. Primary hierarchical sway + synchronized rain/wind droop (exact match at foliage flutter == 0!)
		float sway_osc = sin(TIME * wspd - along * 0.38);
		float main_disp = (sway_osc * 0.55 + 0.45 + gust * 1.15) * wstr * wind_bend_scale * weight;
		float droop_y = -(wetness * 0.11 + wstr * 0.05 + gust * 0.06) * weight;

		vec3 world_offset = vec3(wdir.x * main_disp, droop_y, wdir.y * main_disp);
		VERTEX += inverse(mat3(MODEL_MATRIX)) * world_offset;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	hd2d_apply_occlusion_clip(VERTEX, v_world_pos, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD, PROJECTION_MATRIX, INV_VIEW_MATRIX);

	vec3 col = albedo_color.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, UV).rgb;
	}
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	float wetness = clamp(hd2d_rain_params.y, 0.0, 1.0);
	// Wet roofs, timber & stone darken subtly and catch rain sheen when raining!
	col *= mix(vec3(1.0), vec3(0.76, 0.78, 0.84), wetness * (use_emission ? 0.0 : 1.0));
	ALBEDO = col;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	float base_r = use_roughness_tex ? max(roughness_val, texture(roughness_tex, UV).g) : roughness_val;
	ROUGHNESS = mix(base_r, max(0.24, base_r * 0.46), wetness * (use_emission ? 0.0 : 1.0));
	METALLIC = metallic_val;
	SPECULAR = mix(specular_val, 0.48, wetness * (use_emission ? 0.0 : 1.0));

	if (use_emission && emission_energy > 0.001) {
		if (use_emission_tex) {
			EMISSION = texture(emission_tex, UV).rgb * emission_energy;
		} else {
			EMISSION = emission_color.rgb * emission_energy;
		}
	}
}
