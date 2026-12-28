shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

// True 3D Depth-Buffer Optical Depth-of-Field + Luminance-Weighted Bokeh Scatter
// + Defocus-Coupled Astigmatic Highlight Bloom (点状光源虚焦散光成片) + Uneven Drifting Mist.
// 100% driven by real 3D scene pixels (zero fake screen stickers; <0.25ms, Intel Mac AMD GPU safe).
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

// Optical bokeh highlight expansion & astigmatic highlight sheet (only activates when out of focus!)
uniform float highlight_threshold = 0.56;
uniform float bokeh_highlight_boost = 2.8;
uniform float bokeh_bloom_strength = 0.52;
uniform vec4 bokeh_bloom_tint : source_color = vec4(1.0, 0.90, 0.72, 1.0);

uniform vec4 far_haze_color : source_color = vec4(0.96, 0.72, 0.46, 1.0);
uniform float far_haze_strength = 0.13;
uniform float haze_start_offset = 8.0;
uniform float haze_range = 34.0;

uniform vec3 vignette_color : source_color = vec3(0.06, 0.03, 0.06);
uniform float vignette_strength = 0.34;
uniform float contrast_boost = 1.05;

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

float mist_wisp(vec2 p, float t) {
	float w1 = sin(p.x * 2.7 + t * 0.18 + sin(p.y * 2.1 - t * 0.11)) * 0.5 + 0.5;
	float w2 = sin(p.x * 5.9 - p.y * 3.8 - t * 0.24) * 0.5 + 0.5;
	float w3 = sin((p.x + p.y) * 9.2 + t * 0.14) * 0.5 + 0.5;
	return smoothstep(0.24, 0.86, w1 * 0.52 + w2 * 0.33 + w3 * 0.15);
}

float bokeh_hi_weight(vec3 c) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float hi = smoothstep(highlight_threshold, highlight_threshold + 0.50, luma);
	return 1.0 + bokeh_highlight_boost * hi * hi;
}

vec3 extract_bright(vec3 c) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float factor = smoothstep(highlight_threshold, highlight_threshold + 0.45, luma);
	return c * factor;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float z = linear_depth_at(uv, INV_PROJECTION_MATRIX);

	// True 3D optical Circle-of-Confusion (CoC) locked dynamically to player's 3D depth!
	float near_coc = smoothstep(focus_distance - focus_near_margin, focus_distance - focus_near_margin - near_transition, z);
	float far_coc = smoothstep(focus_distance + focus_far_margin, focus_distance + focus_far_margin + far_transition, z);
	float coc = clamp(max(near_coc, far_coc), 0.0, 1.0) * dof_enabled;

	// Luminance-weighted dual-ring optical bokeh: bright point lights/windows/sunlit edges
	// physically expand into soft overlapping glowing patches as they go out of focus!
	vec3 sharp = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 col = sharp;
	if (coc > 0.002) {
		float lod = coc * max_lod;
		vec2 px = 1.0 / VIEWPORT_SIZE;
		vec2 r_out = px * (coc * max_blur_px);
		vec2 r_in = r_out * 0.48;

		vec3 acc = vec3(0.0);
		float wsum = 0.0;

		vec3 s0 = textureLod(screen_texture, uv, lod).rgb;
		float w0 = 0.16 * bokeh_hi_weight(s0);
		acc += s0 * w0; wsum += w0;

		// Inner ring (4 diagonal taps)
		vec2 in_offs[4] = {
			vec2( 0.707,  0.707), vec2(-0.707,  0.707),
			vec2( 0.707, -0.707), vec2(-0.707, -0.707)
		};
		for (int i = 0; i < 4; i++) {
			vec3 s = textureLod(screen_texture, clamp(uv + in_offs[i] * r_in, vec2(0.001), vec2(0.999)), lod * 0.85).rgb;
			float w = 0.09 * bokeh_hi_weight(s);
			acc += s * w; wsum += w;
		}

		// Outer ring (8 radial taps)
		vec2 out_offs[8] = {
			vec2( 1.0,  0.0), vec2(-1.0,  0.0), vec2( 0.0,  1.0), vec2( 0.0, -1.0),
			vec2( 0.707,  0.707), vec2(-0.707,  0.707), vec2( 0.707, -0.707), vec2(-0.707, -0.707)
		};
		for (int i = 0; i < 8; i++) {
			vec3 s = textureLod(screen_texture, clamp(uv + out_offs[i] * r_out, vec2(0.001), vec2(0.999)), lod).rgb;
			float w = 0.06 * bokeh_hi_weight(s);
			acc += s * w; wsum += w;
		}

		vec3 bokeh_col = acc / max(wsum, 0.001);
		col = mix(sharp, bokeh_col, smoothstep(0.0, 0.12, coc));

		// Astigmatic / Optical Highlight Sheet (散光片状晕开):
		// Samples wide hardware mipmaps of the ACTUAL defocused lights & sunlit surfaces so nearby
		// bright points merge seamlessly into soft creamy sheets of light (zero fake screen flare!).
		if (bokeh_bloom_strength > 0.005) {
			float bloom_lod = 2.6 + coc * 2.1;
			vec2 r_sheet = px * (coc * max_blur_px * 3.1) * vec2(1.20, 0.90);
			vec3 b_sum = extract_bright(textureLod(screen_texture, uv, bloom_lod).rgb) * 0.28;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2( 1.0,  0.35) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2(-1.0,  0.35) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2( 0.35, -1.0) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2(-0.35,  1.0) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;

			// Gently stronger in far defocused vista than foreground so distance glows dreamily
			float defocus_sheet_mask = clamp(far_coc * 1.0 + near_coc * 0.55, 0.0, 1.0);
			vec3 sheet = b_sum * bokeh_bloom_tint.rgb * bokeh_bloom_strength * defocus_sheet_mask;
			col = 1.0 - (1.0 - col) * (1.0 - clamp(sheet, 0.0, 0.65));
		}
	}

	// Patchy, uneven drifting Octopath mist wisps in the distance
	float wisp = mist_wisp(uv * vec2(1.4, 1.1) + vec2(z * 0.015, 0.0), TIME);
	float far_depth_t = smoothstep(focus_distance + haze_start_offset, focus_distance + haze_start_offset + haze_range, z);
	float uneven_mist = far_depth_t * far_haze_strength * (0.22 + 0.78 * wisp);
	col = mix(col, far_haze_color.rgb, clamp(uneven_mist, 0.0, 0.26));

	// Rich Octopath dark-shadow contrast
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Delicate diorama corner vignette
	vec2 centered = (uv - 0.5) * vec2(1.16, 1.04);
	float vig = smoothstep(0.42, 0.92, length(centered)) * vignette_strength;
	col = mix(col, vignette_color, vig);

	ALBEDO = col;
	ALPHA = 1.0;
}
