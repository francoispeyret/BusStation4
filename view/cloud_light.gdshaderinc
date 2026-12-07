// Direction du soleil ou de la lune et intensité de l’éclairage des nuages.
global uniform vec4 cloud_light_source;
// Dérive en mètres, couverture moyenne et part de clarté lunaire.
global uniform vec4 cloud_light_weather;
global uniform float course_paint_scroll;
uniform sampler2D cloud_noise : hint_default_black, filter_linear_mipmap, repeat_enable;

const float CLOUD_LIGHT_HEIGHT = 116.0;
const vec2 CLOUD_NOISE_SPAN = vec2(1080.0, 710.0);
const float CLOUD_DETAIL_SCALE = 2.13;
const vec2 CLOUD_DETAIL_OFFSET = vec2(0.71, 0.38);

vec2 cloud_noise_uv(vec2 cloud_xz) {
	vec2 point = cloud_xz - vec2(0.0, course_paint_scroll) - cloud_light_weather.xy;
	vec2 oblique = vec2(0.92 * point.x + 0.39 * point.y, -0.39 * point.x + 0.92 * point.y);
	return oblique / CLOUD_NOISE_SPAN + vec2(0.29, 0.22);
}

float cloud_opacity(float body, float detail, float feather) {
	float density = mix(body, detail, 0.13);
	float threshold = mix(0.62, 0.40, cloud_light_weather.z);
	return smoothstep(threshold - feather, threshold + feather, density);
}

// Position sur la couche nuageuse en mètres dans le repère du rendu.
float cloud_coverage(vec2 cloud_xz) {
	vec2 uv = cloud_noise_uv(cloud_xz);
	// La couche vue au ras de l’horizon occupe beaucoup plus de texels par pixel.
	float body = texture(cloud_noise, uv, 0.65).r;
	float detail = texture(cloud_noise, uv * CLOUD_DETAIL_SCALE + CLOUD_DETAIL_OFFSET, 0.65).r;
	return cloud_opacity(body, detail, 0.065);
}

float cloud_shadow_coverage(vec2 cloud_xz, float footprint) {
	vec2 uv = cloud_noise_uv(cloud_xz);
	vec2 texels = footprint * vec2(textureSize(cloud_noise, 0)) / CLOUD_NOISE_SPAN;
	float mip = log2(max(1.0, max(texels.x, texels.y)));
	float body = textureLod(cloud_noise, uv, mip).r;
	float detail_mip = mip + log2(CLOUD_DETAIL_SCALE);
	float detail = textureLod(cloud_noise, uv * CLOUD_DETAIL_SCALE + CLOUD_DETAIL_OFFSET, detail_mip).r;
	return cloud_opacity(body, detail, 0.18);
}
