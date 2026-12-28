shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled;

// Draws a soft warm-gold character silhouette ONLY when the player is occluded behind a solid 3D wall/building!
// Replaces destructive wall-vanishing so architecture stays 100% solid while player position is always readable.
uniform sampler2D sprite_tex : source_color, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.84, 0.44, 0.68);
uniform vec2 frame_uv_offset = vec2(0.0, 0.0);
uniform vec2 frame_uv_scale = vec2(0.125, 0.25);

void fragment() {
	vec2 uv = UV * frame_uv_scale + frame_uv_offset;
	float a = texture(sprite_tex, uv).a;
	if (a < 0.45) {
		discard;
	}
	// Godot 4 Reverse-Z: closer objects have LARGER depth value in depth_tex!
	// If scene_depth > FRAGCOORD.z + bias, a solid obstacle is in front of the player -> reveal silhouette!
	float scene_depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (scene_depth <= FRAGCOORD.z + 0.0004) {
		discard;
	}
	ALBEDO = silhouette_color.rgb;
	ALPHA = silhouette_color.a;
}
