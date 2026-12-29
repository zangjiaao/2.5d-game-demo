shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;

global uniform vec4 hd2d_rain_params;
uniform float density : hint_range(0.0, 1.0) = 0.18;
varying vec2 life;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise2d(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	life = INSTANCE_CUSTOM.xy;
	float size = (0.35 + 1.52 * life.x) * (0.84 + 0.32 * life.y);
	VERTEX.xy *= vec2(size, size * 1.22);
	mat4 facing = INV_VIEW_MATRIX;
	facing[3] = MODEL_MATRIX[3];
	MODELVIEW_MATRIX = VIEW_MATRIX * facing;
}

void fragment() {
	float age = life.x;
	vec2 p = UV * 2.0 - 1.0;
	// Advect two scales of noise with the puff. No bright core or additive glow.
	vec2 flow = p * 1.9 + vec2(life.y * 57.0, life.y * 31.0 + age * 2.8);
	float mist = noise2d(flow) * 0.7 + noise2d(flow * 2.4 + age) * 0.3;
	float edge = length(p) + (mist - 0.5) * 0.72;
	float veil = (1.0 - smoothstep(0.12, 0.84, edge)) * (1.0 - smoothstep(0.82, 1.0, length(p)));
	float fade = smoothstep(0.0, 0.014, age) * pow(1.0 - age, 1.55);
	ALBEDO = mix(vec3(0.72, 0.65, 0.58), vec3(0.35, 0.39, 0.46), hd2d_rain_params.x);
	ALPHA = density * fade * veil * (0.65 + life.y * 0.7);
}
