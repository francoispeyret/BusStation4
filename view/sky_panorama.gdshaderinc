#include "res://view/paint_light.gdshaderinc"

uniform vec4 horizon : source_color = vec4(0.62, 0.82, 0.76, 1.0);
uniform vec4 zenith : source_color = vec4(0.09, 0.55, 0.65, 1.0);
uniform float night = 0.0;
uniform float sky_exposure = 1.0;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_next : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_rain : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_snow : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D panorama_alien : source_color, filter_linear_mipmap, repeat_disable;
uniform bool panorama_night = false;
uniform bool panorama_next_night = false;
uniform vec4 panorama_yaws = vec4(0.0);
uniform vec4 panorama_weights = vec4(0.0);
uniform vec2 ground_horizon = vec2(0.0);
uniform float alien_shadow = 0.0;

// Pondérations des deux paysages à la borne. Les quatre accents restent indépendants.
global uniform vec4 land_light; // forêt de jour, mesa, désert, village
global uniform vec4 sea_light; // plage, pont, passage de la baleine, neige
global uniform vec4 sky_light_mix; // avant-jour, aube alpine, percée cuivrée, pluie en ville

// Le même lavis est échantillonné dans le ciel, les flaques et la mer.
vec3 painted_horizon(vec3 paint, float elevation) {
	float y = max(0.0, elevation);
	float low = exp(-12.0 * y);
	float value = dot(paint, vec3(0.25, 0.60, 0.15));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Retrouver la valeur du pigment du panorama pour modeler les nuages.
	value = sqrt(max(0.0, value));
#endif
	vec3 hue = mix(vec3(0.087, 0.16, 0.43), vec3(1.0, 0.33, 0.43), low);
	paint = mix(paint, pigment_rgb(hue * (0.78 + 0.53 * value)), sky_light_mix.x);
	vec3 peach = mix(vec3(0.42, 0.41, 0.72), vec3(1.0, 0.62, 0.48), exp(-3.9 * y));
	paint = mix(paint, pigment_rgb(peach * (0.77 + 0.41 * value)), sky_light_mix.y * 0.87);
	paint = mix(paint, paint * pigment_rgb(vec3(0.30, 0.45, 0.63)), sky_light_mix.w);
	float dust = land_light.z * (1.0 - night) * low;
	paint = mix(paint, pigment_rgb(vec3(1.0, 0.84, 0.60)), 0.63 * dust);
	vec3 marine = vec3(0.015, 0.07, 0.14) + vec3(0.18, 0.79, 0.72) * (0.30 * low + value * value * 1.17);
	paint = mix(paint, pigment_rgb(marine), sea_light.z);
	return paint;
}

const float HALF_TURN = 3.14159265;

float around(float angle) {
	return mod(angle + HALF_TURN, 2.0 * HALF_TURN) - HALF_TURN;
}

vec3 sky_gradient(float height) {
	float gradient = 0.72 * smoothstep(-0.05, 0.27, height) + 0.28 * smoothstep(-0.01, 0.77, height);
	return mix(horizon.rgb, zenith.rgb, gradient) * sky_exposure;
}

vec3 panorama_color(sampler2D source, float heading, float latitude, float blur, bool starry) {
	float azimuth = around(heading);
	float elevation = abs(latitude);
	vec2 uv;
	uv.x = 0.5 + (azimuth + 0.58 * sin(azimuth)) / (2.0 * HALF_TURN);
	if (starry) {
		// Les nuits au format 3:1 descendent jusqu'à l'horizon. Garder la même
		// échelle angulaire sur toute la bande visible pour préserver les étoiles.
		uv.y = clamp(0.98 - 2.60 * latitude, 0.0, 1.0);
	} else {
		// Garder le cadrage de conduite près de l'horizon. Plus haut, prolonger
		// la courbe par sa tangente pour ne pas étirer les nuages en plan large.
		float anchor = abs(min(latitude, 0.22));
		float divisor = mix(0.095, 1.0, anchor);
		float vertical = anchor / divisor + (elevation - anchor) * 0.095 / (divisor * divisor);
		uv.y = mix(0.55, latitude >= 0.0 ? 0.0 : 1.0, min(vertical, 1.0));
		// Diffuser les couleurs du bord haut jusqu'au zénith avec les mipmaps.
		blur += 6.0 * (1.0 - smoothstep(0.0, 0.02, uv.y)) + 4.0 * smoothstep(0.45, 0.88, latitude);
	}
	// Calculer les dérivées de texture sur les deux côtés du raccord, avant
	// la branche. Sinon le niveau de mipmap peut sauter sur une colonne.
	vec3 color = texture(source, uv, blur).rgb;
	float edge = min(uv.x, 1.0 - uv.x);
	if (edge < 0.035) {
		// Éviter un niveau de mipmap trop flou au saut de longitude.
		vec3 border = textureLod(source, uv, blur).rgb;
		vec3 opposite = textureLod(source, vec2(1.0 - uv.x, uv.y), blur).rgb;
		border = mix(0.5 * (border + opposite), border, smoothstep(0.0, 0.035, edge));
		color = mix(border, color, smoothstep(0.02, 0.035, edge));
	}
	if (starry) {
		// Réserver aux voiles nocturnes assez de lumière pour que le fondu
		// d'exposition ne les écrase pas dans le noir.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		color = color * 1.64 + zenith.rgb * 0.22;
#else
		color = color * 2.45 + zenith.rgb * 0.40;
#endif
		color = mix(zenith.rgb, color, smoothstep(0.0, 0.24, uv.y));
	} else if (elevation > 0.88) {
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
	// Découvrir davantage de ciel face à la route pour ne pas étirer
	// les amas d’étoiles et les trouées sur toute la largeur de l’écran.
	float heading = azimuth + 0.78 * sin(azimuth);
	vec3 paint = vec3(0.0);
	if (weights.x > 0.0) {
		paint += weights.x * panorama_color(panorama, heading + panorama_yaws.x, latitude, blur, panorama_night);
	}
	if (weights.y > 0.0) {
		paint += weights.y * panorama_color(panorama_next, heading + panorama_yaws.y, latitude, blur, panorama_next_night);
	}
	vec3 weather_grade = mix(vec3(1.0), vec3(0.42, 0.49, 0.65), night);
	if (weights.z > 0.0) {
		paint += weights.z * weather_grade * panorama_color(panorama_rain, azimuth + panorama_yaws.z, latitude, blur, false);
	}
	if (weights.w > 0.0) {
		paint += weights.w * weather_grade * panorama_color(panorama_snow, azimuth + panorama_yaws.w, latitude, blur, false);
	}
	if (alien_shadow > 0.0) {
		vec3 clouds = panorama_color(panorama_alien, azimuth + 0.58, latitude, blur, false);
		// Plus de violet sous l’OVNI, avec les contrastes et les coups de pinceau du panorama.
		float value = dot(clouds, vec3(0.2126, 0.7152, 0.0722));
		vec3 alien_grade = mix(clouds, value * vec3(0.69, 0.60, 0.99), 0.68);
		paint += alien_shadow * alien_grade;
	}
	return painted_horizon(paint, elevations.x) * sky_exposure;
}
