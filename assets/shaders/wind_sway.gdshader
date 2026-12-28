shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform vec4 hd2d_wind_params;
global uniform vec4 hd2d_rain_params;

uniform vec4 albedo_color : source_color = vec4(0.92, 0.32, 0.28, 1.0);
uniform float sway_speed = 2.4;
uniform float sway_strength = 0.06;
uniform float phase_offset = 0.0;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wdir = hd2d_wind_params.xy;
	float wlen = length(wdir);
	wdir = (wlen > 0.001) ? (wdir / wlen) : vec2(1.0, 0.25);
	float wstr = max(0.20, hd2d_wind_params.z);
	float wspd = max(1.0, hd2d_wind_params.w);
	float along = dot(wpos.xz, wdir);
	float gust = sin(TIME * wspd * 0.58 - along * 0.22) * 0.5 + 0.5;
	float flap = sin(TIME * (sway_speed + wspd * 1.6) - along * 0.5 + phase_offset) * (sway_strength + wstr * 0.14 + gust * gust * hd2d_rain_params.z * 0.08);
	float tip_w = clamp(UV.y, 0.0, 1.0);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(wdir.x * flap * tip_w, -hd2d_rain_params.y * 0.04 * tip_w, wdir.y * flap * tip_w);
}

void fragment() {
	// Crisp triangular festival pennant shape (wide top at UV.y=0, pointed tip at UV.y=1)
	float half_width = max(0.0, 1.0 - UV.y) * 0.5;
	if (abs(UV.x - 0.5) > half_width) {
		discard;
	}
	float wetness = clamp(hd2d_rain_params.y, 0.0, 1.0);
	float shade = mix(1.06, 0.86, UV.y);
	ALBEDO = albedo_color.rgb * shade * mix(1.0, 0.72, wetness);
	ROUGHNESS = mix(0.86, 0.42, wetness);
}
