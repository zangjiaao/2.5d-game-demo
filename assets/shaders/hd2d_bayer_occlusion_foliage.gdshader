shader_type spatial;
render_mode depth_draw_opaque, cull_disabled;

// Double-Sided Pixel Foliage Shader (Scheme D Bayer Occlusion + Hierarchical Global Wind + Independent Rain!)
// Vertex Color (COLOR_0 baked in Blender):
//   R = overall trunk-to-crown sway weight (0 at anchor, 1 at free tip)
//   G = outer leaf-tip high-frequency flutter weight
//   B = per-card phase offset (organic desync across crossed cards)
//   A = foliage mask

#include "res://assets/shaders/hd2d_bayer_occlusion_common.gdshaderinc"

global uniform vec4 hd2d_wind_params; // xy = wind dir XZ, z = wind strength (0..1), w = wind speed
global uniform vec4 hd2d_rain_params; // x = rain intensity (0..1), y = wetness (0..1), z = gust intensity (0..1), w = unused

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float alpha_scissor_threshold = 0.55;
uniform float roughness_val = 0.92;
uniform float specular_val = 0.06;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.44, 0.18);
uniform float wind_amplitude = 0.34;
uniform float flutter_amplitude = 0.085;

varying vec3 v_world_pos;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float weight = COLOR.r;
	float flutter = COLOR.g;
	float phase = COLOR.b * 6.2831853;

	vec2 wdir = hd2d_wind_params.xy;
	float wlen = length(wdir);
	wdir = (wlen > 0.001) ? (wdir / wlen) : vec2(1.0, 0.25);
	float wstr = hd2d_wind_params.z;
	float wspd = hd2d_wind_params.w;
	float gust_amp = hd2d_rain_params.z;
	float rain_int = hd2d_rain_params.x;
	float wetness = hd2d_rain_params.y;

	// 1. Traveling spatial gust wave sweeping across the town along wind_dir!
	float along = dot(wpos.xz, wdir);
	float cross_p = dot(wpos.xz, vec2(-wdir.y, wdir.x));
	float gust_wave = sin(TIME * wspd * 0.58 - along * 0.22 + sin(cross_p * 0.15) * 0.6) * 0.5 + 0.5;
	float gust = gust_wave * gust_wave * gust_amp;

	// 2. Primary hierarchical sway (phase scaled by flutter so flutter == 0 is 100% locked to branch tip!)
	float sway_osc = sin(TIME * wspd - along * 0.38 + phase * 0.35 * flutter);
	float main_disp = (sway_osc * 0.55 + 0.45 + gust * 1.15) * wstr * wind_amplitude * weight;

	// 3. Outer leaf-tip high-frequency flutter (strictly 0 at flutter == 0 branch socket!)
	float tip_osc = sin(TIME * (3.8 + wspd * 1.45) + phase + wpos.x * 1.9 + wpos.z * 1.4);
	float tip_disp = tip_osc * (0.28 + wstr * 0.85 + gust * 0.5) * flutter_amplitude * flutter;

	// 4. Synchronized branch-to-crown water/wind droop + flutter-only raindrop patter jitter!
	float rain_hit = sin(TIME * 21.0 + phase * 5.0 + wpos.x * 8.3 + wpos.z * 6.1);
	float rain_jitter = rain_hit * rain_hit * rain_hit * rain_int * 0.045 * flutter;
	float droop_y = -(wetness * 0.11 + wstr * 0.05 + gust * 0.06) * weight - abs(rain_jitter) * 0.7;

	vec3 world_offset = vec3(
		wdir.x * (main_disp + tip_disp) - wdir.y * (tip_disp * 0.45),
		droop_y,
		wdir.y * (main_disp + tip_disp) + wdir.x * (tip_disp * 0.45)
	);

	// Convert world-space displacement cleanly into local mesh space (handles arbitrary tree rotations/scales!)
	VERTEX += inverse(mat3(MODEL_MATRIX)) * world_offset;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 tex = textureLod(albedo_tex, UV, 0.0);
	if (tex.a < alpha_scissor_threshold) {
		discard;
	}

	hd2d_apply_occlusion_clip(VERTEX, v_world_pos, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD, PROJECTION_MATRIX, INV_VIEW_MATRIX);

	float wetness = clamp(hd2d_rain_params.y, 0.0, 1.0);
	// Wet foliage deepens in saturation/value and catches crisp rain specular highlights!
	vec3 dry_col = tex.rgb * albedo_color.rgb;
	vec3 wet_col = dry_col * vec3(0.66, 0.72, 0.76);
	ALBEDO = mix(dry_col, wet_col, wetness);
	ROUGHNESS = mix(roughness_val, 0.36, wetness);
	METALLIC = 0.0;
	SPECULAR = mix(specular_val, 0.42, wetness);
	BACKLIGHT = mix(backlight_color, backlight_color * 0.45, wetness);
}
