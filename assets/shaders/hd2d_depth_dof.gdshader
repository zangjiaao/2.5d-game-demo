shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

// True 3D Depth-Buffer Optical Depth-of-Field (Octopath Traveler Diorama Defocus).
// Uses Reverse-Z linear depth per pixel + hardware mipmap 8-tap bokeh disc (<0.20ms, AMD GPU safe).
// Tall buildings in the player's focal plane stay 100% razor-sharp all the way to their rooftops,
// while nearer foreground objects and farther background alleys/cliffs softly defocus!
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

uniform float focus_distance = 24.5;
uniform float focus_near_margin = 3.8;   // Sharp slab closer than player (meters)
uniform float focus_far_margin = 6.2;    // Sharp slab behind player so nearby houses & roofs stay razor-sharp!
uniform float near_transition = 6.5;     // Foreground defocus ramp distance (meters)
uniform float far_transition = 14.5;     // Background defocus ramp distance (meters)
uniform float max_blur_px = 4.6;
uniform float max_lod = 1.85;
uniform float dof_enabled = 1.0;

uniform vec4 far_haze_color : source_color = vec4(0.96, 0.72, 0.48, 1.0);
uniform float far_haze_strength = 0.22;
uniform float haze_start_offset = 10.0;  // Atmospheric haze begins beyond player + offset (meters)
uniform float haze_range = 34.0;

uniform vec3 vignette_color : source_color = vec3(0.08, 0.04, 0.07);
uniform float vignette_strength = 0.30;
uniform float contrast_boost = 1.05;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth_at(vec2 uv, mat4 inv_proj) {
	float d = textureLod(depth_texture, uv, 0.0).r;
	// Sky / far clip plane
	if (d <= 0.00001) {
		return 250.0;
	}
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -view.z / view.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float z = linear_depth_at(uv, INV_PROJECTION_MATRIX);

	// True 3D optical Circle-of-Confusion (CoC) around focus_distance!
	float near_coc = smoothstep(focus_distance - focus_near_margin, focus_distance - focus_near_margin - near_transition, z);
	float far_coc = smoothstep(focus_distance + focus_far_margin, focus_distance + focus_far_margin + far_transition, z);
	float coc = clamp(max(near_coc, far_coc), 0.0, 1.0) * dof_enabled;

	// Explicit textureLod everywhere (zero quad-derivative seams!)
	vec3 sharp = textureLod(screen_texture, uv, 0.0).rgb;
	vec3 col = sharp;
	if (coc > 0.002) {
		float lod = coc * max_lod;
		vec2 radius = (1.0 / VIEWPORT_SIZE) * (coc * max_blur_px);
		vec3 sum = textureLod(screen_texture, uv, lod).rgb * 0.24;
		sum += textureLod(screen_texture, uv + vec2( 1.0,  0.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-1.0,  0.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.0,  1.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.0, -1.0) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.707,  0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-0.707,  0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2( 0.707, -0.707) * radius, lod).rgb * 0.095;
		sum += textureLod(screen_texture, uv + vec2(-0.707, -0.707) * radius, lod).rgb * 0.095;
		col = mix(sharp, sum, smoothstep(0.0, 0.14, coc));
	}

	// True 3D depth-based atmospheric mist haze (only fades far background, never clouds focal buildings!)
	float haze = smoothstep(focus_distance + haze_start_offset, focus_distance + haze_start_offset + haze_range, z) * far_haze_strength;
	col = mix(col, far_haze_color.rgb, clamp(haze, 0.0, 0.55));

	// Subtle filmic micro-contrast
	col = clamp((col - 0.5) * contrast_boost + 0.5, 0.0, 1.0);

	// Delicate miniature diorama corner vignette
	vec2 centered = (uv - 0.5) * vec2(1.16, 1.04);
	float vig = smoothstep(0.42, 0.92, length(centered)) * vignette_strength;
	col = mix(col, vignette_color, vig);

	ALBEDO = col;
	ALPHA = 1.0;
}
