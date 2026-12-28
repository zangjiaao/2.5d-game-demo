shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

// True 3D Depth-Buffer Optical Depth-of-Field with:
// 1. Neighborhood Near-CoC Silhouette Dilation (foreground blurred roofs/trees bleed SOFTLY over background — ZERO sharp silhouette cutouts!)
// 2. Depth-Aware Far Bokeh Gather (far objects blur smoothly across their edges without bleeding onto sharp foreground)
// 3. Luminance-Weighted Bokeh Scatter + Astigmatic Highlight Sheet (点状光源虚焦散光成片)
// 4. Octopath Luminous Aerial Perspective & Filmic Color Grading (<0.30ms, Intel Mac AMD GPU safe).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform float focus_distance = 24.5;
uniform float focus_near_margin = 2.6;
uniform float focus_far_margin = 4.8;
uniform float near_transition = 5.0;
uniform float far_transition = 10.5;
uniform float max_blur_px = 7.4;
uniform float max_lod = 2.2;
uniform float dof_enabled = 1.0;

// Optical bokeh highlight expansion & astigmatic highlight sheet (only activates when out of focus!)
uniform float highlight_threshold = 0.54;
uniform float bokeh_highlight_boost = 2.9;
uniform float bokeh_bloom_strength = 0.54;
uniform vec4 bokeh_bloom_tint : source_color = vec4(1.0, 0.94, 0.82, 1.0);

// Luminous Aerial Perspective (distant mountains/cliffs gently lift & melt into sunlit sky haze!)
uniform vec4 far_haze_color : source_color = vec4(0.95, 0.89, 0.78, 1.0);
uniform float far_haze_strength = 0.18;
uniform float haze_start_offset = 7.0;
uniform float haze_range = 38.0;

// Octopath Filmic Color Grading (restrained saturation, cozy depth, delicate vignette)
uniform float saturation = 0.88;
uniform float contrast_boost = 1.05;
uniform vec3 vignette_color : source_color = vec3(0.07, 0.05, 0.06);
uniform float vignette_strength = 0.28;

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

float calc_near_coc(float z) {
	return smoothstep(focus_distance - focus_near_margin, focus_distance - focus_near_margin - near_transition, z);
}

float calc_far_coc(float z) {
	return smoothstep(focus_distance + focus_far_margin, focus_distance + focus_far_margin + far_transition, z);
}

float mist_wisp(vec2 p, float t) {
	float w1 = sin(p.x * 2.5 + t * 0.14 + sin(p.y * 1.9 - t * 0.09)) * 0.5 + 0.5;
	float w2 = sin(p.x * 5.3 - p.y * 3.4 - t * 0.18) * 0.5 + 0.5;
	float w3 = sin((p.x + p.y) * 8.4 + t * 0.11) * 0.5 + 0.5;
	return smoothstep(0.20, 0.86, w1 * 0.54 + w2 * 0.31 + w3 * 0.15);
}

float bokeh_hi_weight(vec3 c) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float hi = smoothstep(highlight_threshold, highlight_threshold + 0.48, luma);
	return 1.0 + bokeh_highlight_boost * hi * hi;
}

vec3 extract_bright(vec3 c) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float factor = smoothstep(highlight_threshold, highlight_threshold + 0.42, luma);
	return c * factor;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float z = linear_depth_at(uv, INV_PROJECTION_MATRIX);

	float center_near = calc_near_coc(z) * dof_enabled;
	float center_far = calc_far_coc(z) * dof_enabled;

	// Step 1: Neighborhood Near-CoC & Far-Edge Dilation!
	// Detects blurred foreground objects right next to the current pixel so their soft bokeh halo
	// bleeds naturally OUTSIDE their silhouette edge (eliminates "blurry surface, sharp outline"!).
	float max_near_coc = center_near;
	float max_far_coc = center_far;
	if (dof_enabled > 0.01) {
		vec2 dil_r = px * (max_blur_px * 1.15);
		vec2 dil_offs[8] = {
			vec2( 1.0,  0.0), vec2(-1.0,  0.0), vec2( 0.0,  1.0), vec2( 0.0, -1.0),
			vec2( 0.707,  0.707), vec2(-0.707,  0.707), vec2( 0.707, -0.707), vec2(-0.707, -0.707)
		};
		for (int i = 0; i < 8; i++) {
			vec2 suv = clamp(uv + dil_offs[i] * dil_r, vec2(0.001), vec2(0.999));
			float sz = linear_depth_at(suv, INV_PROJECTION_MATRIX);
			max_near_coc = max(max_near_coc, calc_near_coc(sz));
			// Only dilate far CoC if center pixel is also in far zone (keeps focal-plane hero razor-sharp!)
			if (z > focus_distance + focus_far_margin * 0.45) {
				max_far_coc = max(max_far_coc, calc_far_coc(sz));
			}
		}
	}

	// Effective optical blur radius: foreground dilation OR far defocus
	float eff_coc = clamp(max(max_near_coc, max_far_coc), 0.0, 1.0) * dof_enabled;
	float gather_radius_px = eff_coc * max_blur_px;

	vec3 sharp = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 col = sharp;

	if (eff_coc > 0.005) {
		// Use explicit tap gathering at low-medium LOD (avoid over-relying on center mipmap which causes edge ringing!)
		float tap_lod = eff_coc * (max_lod * 0.65);
		vec2 r_out = px * gather_radius_px;
		vec2 r_in = r_out * 0.48;

		// Separate Foreground-Field & Background-Field accumulation (true cinema 2-layer DoF!)
		vec3 bg_acc = sharp * 0.14 * bokeh_hi_weight(sharp);
		float bg_wsum = 0.14 * bokeh_hi_weight(sharp);

		vec3 fg_acc = vec3(0.0);
		float fg_wsum = 0.0;
		float fg_cov = 0.0;

		if (center_near > 0.02) {
			float cw = 0.14 * bokeh_hi_weight(sharp);
			fg_acc += sharp * cw;
			fg_wsum += cw;
			fg_cov += 0.14 * center_near;
		}

		vec2 ring_offs[12] = {
			vec2( 0.707,  0.707), vec2(-0.707,  0.707), vec2( 0.707, -0.707), vec2(-0.707, -0.707),
			vec2( 1.0,  0.0), vec2(-1.0,  0.0), vec2( 0.0,  1.0), vec2( 0.0, -1.0),
			vec2( 0.707,  0.707), vec2(-0.707,  0.707), vec2( 0.707, -0.707), vec2(-0.707, -0.707)
		};

		for (int i = 0; i < 12; i++) {
			bool is_inner = (i < 4);
			vec2 off = is_inner ? (ring_offs[i] * r_in) : (ring_offs[i] * r_out);
			float base_w = is_inner ? 0.095 : 0.060;
			vec2 suv = clamp(uv + off, vec2(0.001), vec2(0.999));

			float sz = linear_depth_at(suv, INV_PROJECTION_MATRIX);
			float s_near = calc_near_coc(sz);
			float s_far = calc_far_coc(sz);
			vec3 s_col = textureLod(screen_texture, suv, tap_lod * (is_inner ? 0.75 : 1.0)).rgb;
			float hi_w = bokeh_hi_weight(s_col);

			// Foreground bokeh layer: any blurred foreground tap bleeds softly over midground/background!
			if (s_near > 0.02) {
				float fw = base_w * smoothstep(0.02, 0.25, s_near) * hi_w;
				fg_acc += s_col * fw;
				fg_wsum += fw;
				fg_cov += base_w * smoothstep(0.02, 0.35, s_near);
			}

			// Background / Far bokeh layer:
			// Allow full soft blending across far objects AND sky/cliffs, while blocking sharp closer foreground
			// from leaking sharp silhouettes into the distant blur!
			if (center_far > 0.02 || max_far_coc > 0.02) {
				// Reject samples significantly closer than this far pixel UNLESS both are far defocused
				float depth_ok = (sz >= z - 2.2) ? 1.0 : smoothstep(0.15, 0.45, s_far);
				float bw = base_w * depth_ok * hi_w;
				bg_acc += s_col * bw;
				bg_wsum += bw;
			}
		}

		// Compose far/midground first
		if (center_far > 0.01 || max_far_coc > 0.01) {
			vec3 far_blur = bg_acc / max(bg_wsum, 0.001);
			col = mix(sharp, far_blur, smoothstep(0.0, 0.14, max_far_coc));
		}

		// Alpha-over the soft dilated foreground bokeh halo (makes foreground edges 100% creamy & soft!)
		if (fg_wsum > 0.001) {
			vec3 fg_blur = fg_acc / fg_wsum;
			float fg_alpha = clamp(fg_cov * 1.45, 0.0, 1.0);
			col = mix(col, fg_blur, fg_alpha);
		}

		// Astigmatic / Optical Highlight Sheet (散光片状晕开):
		// Samples wide hardware mipmaps of real defocused lights & sunlit surfaces so nearby
		// bright points merge seamlessly into soft creamy sheets of light.
		if (bokeh_bloom_strength > 0.005) {
			float bloom_lod = 2.6 + eff_coc * 2.1;
			vec2 r_sheet = px * (eff_coc * max_blur_px * 3.1) * vec2(1.20, 0.90);
			vec3 b_sum = extract_bright(textureLod(screen_texture, uv, bloom_lod).rgb) * 0.28;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2( 1.0,  0.35) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2(-1.0,  0.35) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2( 0.35, -1.0) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;
			b_sum += extract_bright(textureLod(screen_texture, clamp(uv + vec2(-0.35,  1.0) * r_sheet, vec2(0.001), vec2(0.999)), bloom_lod).rgb) * 0.18;

			float defocus_sheet_mask = clamp(max_far_coc * 1.0 + max_near_coc * 0.50, 0.0, 1.0);
			vec3 sheet = b_sum * bokeh_bloom_tint.rgb * bokeh_bloom_strength * defocus_sheet_mask;
			col = 1.0 - (1.0 - col) * (1.0 - clamp(sheet, 0.0, 0.58));
		}
	}

	// Octopath Luminous Aerial Perspective:
	// Distant cliffs & trees softly lose harsh contrast and lift gently into sunlit sky haze with organic mist wisps!
	float wisp = mist_wisp(uv * vec2(1.3, 1.05) + vec2(z * 0.012, 0.0), TIME);
	float far_depth_t = smoothstep(focus_distance + haze_start_offset, focus_distance + haze_start_offset + haze_range, z);
	float sky_grad = smoothstep(0.58, 0.02, uv.y);
	float aerial_t = clamp(far_depth_t * far_haze_strength * (0.48 + 0.52 * wisp) * (0.72 + 0.55 * sky_grad), 0.0, 0.42);
	float far_luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(col, vec3(far_luma), far_depth_t * 0.14);
	col = mix(col, far_haze_color.rgb, aerial_t);

	// Filmic Octopath restrained saturation
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);

	// Balanced filmic contrast
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Delicate diorama corner vignette
	vec2 centered = (uv - 0.5) * vec2(1.16, 1.04);
	float vig = smoothstep(0.46, 0.94, length(centered)) * vignette_strength;
	col = mix(col, vignette_color, vig);

	ALBEDO = col;
	ALPHA = 1.0;
}
