shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

// True 3D Depth-Buffer Optical Depth-of-Field + Octopath Subtle Uneven Drifting Mist Wisps.
// Dual-ring 12-tap optical bokeh disc using hardware mipmaps (<0.25ms, Intel Mac AMD GPU safe).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform float focus_distance = 24.5;
uniform float focus_near_margin = 2.6;
uniform float focus_far_margin = 4.8;
uniform float near_transition = 5.0;
uniform float far_transition = 10.5;
uniform float max_blur_px = 6.8;
uniform float max_lod = 2.35;
uniform float dof_enabled = 1.0;

uniform vec4 far_haze_color : source_color = vec4(0.95, 0.74, 0.50, 1.0);
uniform float far_haze_strength = 0.14;  // Delicate Octopath whisper — NEVER a milky blanket!
uniform float haze_start_offset = 8.0;
uniform float haze_range = 34.0;

uniform vec4 sun_halo_color : source_color = vec4(1.0, 0.84, 0.58, 1.0);
uniform float sun_halo_strength = 0.08;  // Subtle uneven light catching mist pockets!

uniform vec3 vignette_color : source_color = vec3(0.06, 0.03, 0.06);
uniform float vignette_strength = 0.34;
uniform float contrast_boost = 1.06;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth_at(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_texture, uv, 0.0).r;
	if (d <= 0.00001) {
		return 250.0;
	}
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -view.z / view.w;
}

// Lightweight organic 2-layer drifting mist wisp pattern (zero texture fetches, patchy & uneven like Octopath!)
float mist_wisp(vec2 p, float t) {
	float w1 = sin(p.x * 2.7 + t * 0.18 + sin(p.y * 2.1 - t * 0.11)) * 0.5 + 0.5;
	float w2 = sin(p.x * 5.9 - p.y * 3.8 - t * 0.24) * 0.5 + 0.5;
	float w3 = sin((p.x + p.y) * 9.2 + t * 0.14) * 0.5 + 0.5;
	return smoothstep(0.24, 0.86, w1 * 0.52 + w2 * 0.33 + w3 * 0.15);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float z = linear_depth_at(uv, INV_PROJECTION_MATRIX);

	// True 3D optical Circle-of-Confusion (CoC) locked dynamically to player's 3D depth!
	float near_coc = smoothstep(focus_distance - focus_near_margin, focus_distance - focus_near_margin - near_transition, z);
	float far_coc = smoothstep(focus_distance + focus_far_margin, focus_distance + focus_far_margin + far_transition, z);
	float coc = clamp(max(near_coc, far_coc), 0.0, 1.0) * dof_enabled;

	// Dual-ring 12-tap creamy miniature lens bokeh (explicit textureLod everywhere — zero seams!)
	vec3 sharp = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 col = sharp;
	if (coc > 0.002) {
		float lod = coc * max_lod;
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vec2 r_out = px * (coc * max_blur_px);
		vec2 r_in = r_out * 0.48;
		vec3 sum = textureLod(screen_texture, uv, lod).rgb * 0.16;
		sum += textureLod(screen_texture, uv + vec2( 0.707,  0.707) * r_in, lod * 0.85).rgb * 0.09;
		sum += textureLod(screen_texture, uv + vec2(-0.707,  0.707) * r_in, lod * 0.85).rgb * 0.09;
		sum += textureLod(screen_texture, uv + vec2( 0.707, -0.707) * r_in, lod * 0.85).rgb * 0.09;
		sum += textureLod(screen_texture, uv + vec2(-0.707, -0.707) * r_in, lod * 0.85).rgb * 0.09;
		sum += textureLod(screen_texture, uv + vec2( 1.0,  0.0) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2(-1.0,  0.0) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2( 0.0,  1.0) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2( 0.0, -1.0) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2( 0.707,  0.707) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2(-0.707,  0.707) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2( 0.707, -0.707) * r_out, lod).rgb * 0.06;
		sum += textureLod(screen_texture, uv + vec2(-0.707, -0.707) * r_out, lod).rgb * 0.06;
		col = mix(sharp, sum, smoothstep(0.0, 0.12, coc));
	}

	// Patchy, uneven drifting Octopath mist wisps in the distance (preserves deep rich shadows in clear pockets!)
	float wisp = mist_wisp(uv * vec2(1.4, 1.1) + vec2(z * 0.015, 0.0), TIME);
	float far_depth_t = smoothstep(focus_distance + haze_start_offset, focus_distance + haze_start_offset + haze_range, z);
	float uneven_mist = far_depth_t * far_haze_strength * (0.22 + 0.78 * wisp);
	col = mix(col, far_haze_color.rgb, clamp(uneven_mist, 0.0, 0.30));

	// Subtle uneven sunlit mist glow catching only drifting wisp pockets in upper far distance
	float radial_top = 1.0 - clamp(length((uv - vec2(0.5, 0.08)) * vec2(1.0, 1.5)), 0.0, 1.0);
	float halo = pow(radial_top, 2.0) * far_depth_t * (0.35 + 0.65 * wisp) * sun_halo_strength;
	col = clamp(col + sun_halo_color.rgb * halo, 0.0, 1.0);

	// Rich Octopath dark-shadow contrast
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Delicate diorama corner vignette
	vec2 centered = (uv - 0.5) * vec2(1.16, 1.04);
	float vig = smoothstep(0.42, 0.92, length(centered)) * vignette_strength;
	col = mix(col, vignette_color, vig);

	ALBEDO = col;
	ALPHA = 1.0;
}
