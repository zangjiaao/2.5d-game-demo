// Unified HD-2D Screen-Space Depth-Aware 4x4 Bayer Occlusion Include (Scheme D)
// Shared by BOTH solid buildings (cull_back) and double-sided foliage (cull_disabled).
// Guarantees:
//  - Single shared global player screen UV, view depth, world pos & mask parameters
//  - Unified FRAGCOORD.xy 4x4 Bayer dither matrix (zero per-object random offset!)
//  - Full shadow-pass protection (PROJECTION_MATRIX orthographic check + camera-world-pos check!)
//  - Complete center transparency (0% noise over hero) + smooth 1px pixel-art Bayer transition ring
//  - Multi-elevation protection for roads/floors/bridges under player feet!

global uniform vec4 hd2d_player_screen_depth; // xy = screen_uv, z = player view depth, w = smooth active (0..1)
global uniform vec3 hd2d_player_world_pos;    // player feet world position
global uniform vec3 hd2d_main_cam_world_pos;  // main perspective camera world position (shadow-pass guard)
global uniform vec4 hd2d_occlusion_params;    // x = inner_r_1080p, y = outer_r_1080p, z = center_opacity, w = depth_margin

uniform bool occlusion_enabled = true;
uniform float occlusion_radius_scale = 1.0;   // 1.0 for buildings/arches, 1.15 for tall tree canopies
uniform float min_clip_height_offset = -0.35; // -0.35 for solid buildings (zero floating floor strips); +0.12 for walkable bridges!

float hd2d_bayer4x4(ivec2 p) {
	int idx = (p.y & 3) * 4 + (p.x & 3);
	const float m[16] = float[16](
		 0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
		12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
		 3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
		15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
	);
	return m[idx];
}

void hd2d_apply_occlusion_clip(vec3 view_vertex, vec3 world_pos, vec2 screen_uv, vec2 viewport_size, vec4 fragcoord, mat4 proj_mat, mat4 inv_view_mat) {
	if (!occlusion_enabled) {
		return;
	}
	float active_str = hd2d_player_screen_depth.w;
	if (active_str <= 0.005) {
		return;
	}

	// SHADOW PASS GUARD (Requirement 15):
	// 1. DirectionalLight3D shadow maps use orthographic projection (proj_mat[3][3] > 0.5)
	// 2. Omni/SpotLight3D shadow maps render from light origin, NOT main camera origin!
	if (proj_mat[3][3] > 0.5) {
		return;
	}
	vec3 pass_cam_pos = inv_view_mat[3].xyz;
	if (distance(pass_cam_pos, hd2d_main_cam_world_pos) > 0.35) {
		return;
	}

	// Depth check: strictly clip surfaces IN FRONT of the player!
	float frag_depth = -view_vertex.z;
	float player_depth = hd2d_player_screen_depth.z;
	float depth_margin = hd2d_occlusion_params.w;
	if (frag_depth >= player_depth - depth_margin) {
		return;
	}

	// Multi-elevation protection (Requirements 11 & 12):
	// - Walkable bridges use min_clip_height_offset = +0.12 (protects bridge road under feet, clips overhead when walking underneath!)
	// - Solid buildings use min_clip_height_offset = -0.35 (clips whole building cleanly down to street level with zero floating trims!)
	if (world_pos.y < hd2d_player_world_pos.y + min_clip_height_offset) {
		return;
	}

	// Unified screen-space circular mask (auto-scaled to viewport height relative to 1080p!)
	float res_scale = viewport_size.y / 1080.0;
	vec2 delta_px = (screen_uv - hd2d_player_screen_depth.xy) * viewport_size;
	// Subtle vertical stretch (0.92 on Y) gently frames character headroom & surrounding road!
	float dist_px = length(vec2(delta_px.x, delta_px.y * 0.92));
	float r_in = hd2d_occlusion_params.x * occlusion_radius_scale * res_scale;
	float r_out = hd2d_occlusion_params.y * occlusion_radius_scale * res_scale;

	if (dist_px < r_out) {
		float ring_t = smoothstep(r_in, r_out, dist_px);
		float center_op = hd2d_occlusion_params.z;
		float target_opacity = mix(center_op, 1.0, ring_t);
		float opacity = mix(1.0, target_opacity, active_str);
		if (opacity <= 0.001) {
			discard;
		}
		// Unified screen-pixel 4x4 Bayer matrix (ZERO per-object offset!)
		ivec2 cell = ivec2(floor(fragcoord.xy));
		float threshold = hd2d_bayer4x4(cell);
		if (opacity <= threshold + 0.001) {
			discard;
		}
	}
}
