uniform vec4 horizon : source_color = vec4(0.62, 0.82, 0.76, 1.0);
uniform vec4 zenith : source_color = vec4(0.09, 0.55, 0.65, 1.0);
uniform float night = 0.0;
uniform float sky_exposure = 1.0;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_next : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_rain : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_snow : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_alien : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 panorama_yaws = vec4(0.0);
uniform vec4 panorama_weights = vec4(0.0);
uniform vec2 ground_horizon = vec2(0.0);
uniform float alien_shadow = 0.0;

const float HALF_TURN = 3.14159265;

float around(float angle) {
	return mod(angle + HALF_TURN, 2.0 * HALF_TURN) - HALF_TURN;
}

vec3 sky_gradient(float height) {
	float gradient = 0.72 * smoothstep(-0.05, 0.27, height) + 0.28 * smoothstep(-0.01, 0.77, height);
	return mix(horizon.rgb, zenith.rgb, gradient) * sky_exposure;
}

vec3 panorama_color(sampler2D source, float heading, float latitude, float blur) {
	float azimuth = around(heading);
	float elevation = abs(latitude);
	// Ramener les nuages près de l'horizon dans le cadre incliné de conduite.
	float vertical = elevation / mix(0.095, 1.0, elevation);
	vec2 uv = vec2(0.5 + (azimuth + 0.58 * sin(azimuth)) / (2.0 * HALF_TURN),
		mix(0.55, latitude >= 0.0 ? 0.0 : 1.0, vertical));
	vec3 color;
	float edge = min(uv.x, 1.0 - uv.x);
	if (edge < 0.035) {
		// Éviter un niveau de mipmap trop flou au saut de longitude.
		color = textureLod(source, uv, blur).rgb;
		vec3 opposite = textureLod(source, vec2(1.0 - uv.x, uv.y), blur).rgb;
		color = mix(0.5 * (color + opposite), color, smoothstep(0.0, 0.035, edge));
	} else {
		color = texture(source, uv, blur).rgb;
	}
	if (elevation > 0.88) {
		color = mix(color, texture(source, vec2(0.5, uv.y), blur).rgb, smoothstep(0.88, 1.0, elevation));
	}
	return color;
}

vec2 sky_elevations(vec3 direction) {
	// La courbure du sol dépend de la profondeur dans l'axe de la caméra.
	float slope = min(0.0, dot(direction.xz, ground_horizon)) / max(length(direction.xz), 0.001);
	float horizon_elevation = atan(slope);
	return vec2(asin(clamp(direction.y, -1.0, 1.0)) - horizon_elevation, horizon_elevation);
}

float procedural_sky_weight(vec4 weights) {
	return clamp(1.0 - dot(weights, vec4(1.0)) - alien_shadow, 0.0, 1.0);
}

vec3 sample_sky_panorama(vec3 direction, vec2 elevations, vec4 weights, float blur) {
	float latitude = elevations.x / (0.5 * HALF_TURN - sign(elevations.x) * elevations.y);
	float azimuth = atan(direction.x, -direction.z);
	vec3 paint = vec3(0.0);
	if (weights.x > 0.0) {
		paint += weights.x * panorama_color(panorama, azimuth + panorama_yaws.x, latitude, blur);
	}
	if (weights.y > 0.0) {
		paint += weights.y * panorama_color(panorama_next, azimuth + panorama_yaws.y, latitude, blur);
	}
	vec3 weather_grade = mix(vec3(1.0), vec3(0.42, 0.49, 0.65), night);
	if (weights.z > 0.0) {
		paint += weights.z * weather_grade * panorama_color(panorama_rain, azimuth + panorama_yaws.z, latitude, blur);
	}
	if (weights.w > 0.0) {
		paint += weights.w * weather_grade * panorama_color(panorama_snow, azimuth + panorama_yaws.w, latitude, blur);
	}
	if (alien_shadow > 0.0) {
		vec3 clouds = panorama_color(panorama_alien, azimuth + 0.58, latitude, blur);
		// Plus de violet sous l’OVNI, avec les contrastes et les coups de pinceau du panorama.
		float value = dot(clouds, vec3(0.2126, 0.7152, 0.0722));
		vec3 alien_grade = mix(clouds, value * vec3(0.69, 0.60, 0.99), 0.68);
		paint += alien_shadow * alien_grade;
	}
	return paint * sky_exposure;
}
