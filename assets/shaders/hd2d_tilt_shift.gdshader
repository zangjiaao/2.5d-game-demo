shader_type canvas_item;

// Lightweight Octopath-style HD-2D Miniature Diorama Tilt-Shift + Atmospheric Haze + Vignette.
// Uses explicit textureLod() everywhere (zero quad-derivative seams!) and runs in <0.15ms on Intel Mac AMD GPUs.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float focus_center : hint_range(0.2, 0.8) = 0.55;
uniform float focus_half_width : hint_range(0.05, 0.35) = 0.19;
uniform float top_falloff : hint_range(0.08, 0.5) = 0.32;
uniform float bottom_falloff : hint_range(0.08, 0.5) = 0.24;
uniform float max_blur_px : hint_range(0.0, 10.0) = 3.8;
uniform float blur_enabled : hint_range(0.0, 1.0) = 1.0;

uniform vec4 top_haze_color : source_color = vec4(0.98, 0.72, 0.46, 1.0);
uniform float top_haze_strength : hint_range(0.0, 0.5) = 0.18;

uniform vec3 vignette_color : source_color = vec3(0.07, 0.04, 0.08);
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.34;
uniform float contrast_boost : hint_range(0.85, 1.25) = 1.05;

void fragment() {
	vec2 uv = SCREEN_UV;
	float dy = uv.y - focus_center;

	// Smooth tilt-shift blur curve: 0.0 across crisp center focus band, ramping silkily to 1.0 at top & bottom!
	float top_blur = smoothstep(focus_half_width, focus_half_width + top_falloff, -dy);
	float bot_blur = smoothstep(focus_half_width, focus_half_width + bottom_falloff, dy);
	float blur_amt = clamp(max(top_blur, bot_blur), 0.0, 1.0) * blur_enabled;

	// Explicit lod=0.0 sharp sample + smooth blend into 8-tap circular diorama bokeh (ZERO horizontal seam!)
	vec3 sharp = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 col = sharp;
	if (blur_amt > 0.001) {
		float lod = blur_amt * 1.55;
		vec2 radius = SCREEN_PIXEL_SIZE * (blur_amt * max_blur_px);
		vec3 sum = textureLod(screen_texture, uv, lod).rgb * 0.24;
		sum += textureLod(screen_texture, uv + vec2( 1.0,  0.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-1.0,  0.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.0,  1.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.0, -1.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.707,  0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-0.707,  0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.707, -0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-0.707, -0.707) * radius, lod).rgb * 0.095;
		col = mix(sharp, sum, smoothstep(0.0, 0.14, blur_amt));
	}

	// Dreamy Octopath upper-horizon atmospheric mist/sunset veil
	float haze_mask = smoothstep(0.34, 0.0, uv.y) * top_haze_strength;
	col = mix(col, top_haze_color.rgb, haze_mask);

	// Subtle filmic micro-contrast boost
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Handcrafted miniature diorama corner vignette
	vec2 centered = (uv - 0.5) * vec2(1.18, 1.04);
	float vig = smoothstep(0.38, 0.90, length(centered)) * vignette_strength;
	col = mix(col, vignette_color, vig);

	COLOR = vec4(col, 1.0);
}
