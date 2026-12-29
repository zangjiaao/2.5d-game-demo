shader_type particles;
render_mode disable_velocity;

global uniform vec4 hd2d_wind_params;
global uniform vec4 hd2d_rain_params;

float random01(float n) {
	return fract(sin(n * 31.73 + 17.1) * 4375.31);
}

void start() {
	// Alternate between the two pots in tavern mesh space. Once released, smoke
	// travels in world space so turning the building doesn't turn the wind.
	float seed = float(NUMBER % 8192u);
	float side = (INDEX % 2u == 0u) ? -1.0 : 1.0;
	// Start just inside the rim to hide the interval between successive puffs.
	vec3 mouth = vec3(side * 0.24, -0.07, 0.0);
	mouth.xz += (vec2(random01(seed), random01(seed + 1.7)) - 0.5) * 0.09;
	TRANSFORM = mat4(1.0);
	TRANSFORM[3] = EMISSION_TRANSFORM * vec4(mouth, 1.0);
	VELOCITY = vec3(0.0, 1.25, 0.0);
	// Normalized age, noise phase, lateral drift, lift variation.
	CUSTOM = vec4(0.0, random01(seed + 3.5), random01(seed + 6.8) - 0.5, random01(seed + 8.1));
}

void process() {
	CUSTOM.x = min(1.0, CUSTOM.x + DELTA / LIFETIME);
	float age = CUSTOM.x;
	float wet = hd2d_rain_params.x;
	float gust = hd2d_rain_params.z;
	vec2 wind = hd2d_wind_params.xy;
	vec2 crosswind = vec2(-wind.y, wind.x);
	// Hot smoke rises first. Entrained air slows its ascent and carries it away.
	float exposed = smoothstep(0.0, 0.34, age);
	float phase = TIME * 1.9 - age * 9.0 + TRANSFORM[3].z * 0.6;
	float push = hd2d_wind_params.z * (1.8 + gust * 0.65 * sin(phase));
	float curl = 0.23 * sin(phase * 1.37) + CUSTOM.z * 0.42;
	vec2 drift = wind * push + crosswind * curl;
	drift.x += 0.31 * sin(phase + 1.3) + CUSTOM.z * 0.15;
	float lift = mix(1.26, 0.52, age) * (0.86 + 0.28 * CUSTOM.w) * (1.0 - wet * 0.23);
	vec3 target = vec3(drift.x * exposed, lift, drift.y * exposed);
	VELOCITY = mix(VELOCITY, target, 1.0 - exp(-DELTA * 4.5));
	TRANSFORM[3].xyz += VELOCITY * DELTA;
}
