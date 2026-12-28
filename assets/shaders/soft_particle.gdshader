shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

// Silky radial glowing orb particle shader (replaces harsh square quads with soft bokeh micro-sparks/droplets/dust!).
uniform float glow_boost = 1.6;
uniform float core_sharpness = 2.2;

void vertex() {
	// Camera-facing billboard preserving per-particle scale from GPUParticles3D instance transform
	vec3 scale_v = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	mat4 bb = INV_VIEW_MATRIX;
	bb[0] = vec4(bb[0].xyz * scale_v.x, 0.0);
	bb[1] = vec4(bb[1].xyz * scale_v.y, 0.0);
	bb[2] = vec4(bb[2].xyz * scale_v.z, 0.0);
	bb[3] = MODEL_MATRIX[3];
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
}

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	if (d >= 1.0) {
		discard;
	}
	float radial = pow(clamp(1.0 - d, 0.0, 1.0), core_sharpness);
	float core = pow(clamp(1.0 - d * 1.35, 0.0, 1.0), 2.0) * 0.55;
	ALBEDO = COLOR.rgb * (glow_boost + core);
	ALPHA = clamp(radial * COLOR.a, 0.0, 1.0);
}
