// Direction du soleil ou de la lune et intensité de l’éclairage des nuages.
global uniform vec4 cloud_light_source;
// Dérive en mètres, couverture moyenne et part de clarté lunaire.
global uniform vec4 cloud_light_weather;
global uniform float course_paint_scroll;
uniform sampler2D cloud_noise : hint_default_black, filter_linear_mipmap, repeat_enable;

const float CLOUD_LIGHT_HEIGHT = 108.0;

// Position sur la couche nuageuse en mètres dans le repère du rendu.
float cloud_coverage(vec2 cloud_xz) {
	vec2 point = cloud_xz - vec2(0.0, course_paint_scroll) - cloud_light_weather.xy;
	vec2 oblique = vec2(0.92 * point.x + 0.39 * point.y, -0.39 * point.x + 0.92 * point.y);
	vec2 uv = oblique / vec2(1080.0, 710.0) + vec2(0.29, 0.22);
	// La couche vue au ras de l’horizon occupe beaucoup plus de texels par pixel.
	float body = texture(cloud_noise, uv, 0.65).r;
	float edge = texture(cloud_noise, uv * 2.13 + vec2(0.71, 0.38), 0.65).r;
	float density = mix(body, edge, 0.13);
	float threshold = mix(0.62, 0.40, cloud_light_weather.z);
	return smoothstep(threshold - 0.065, threshold + 0.065, density);
}
