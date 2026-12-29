// Motif et distorsion adaptés de Wind Waker 2d Water Shader (CC0), port Godot 4 par zeludtnecniv.
// https://godotshaders.com/shader/wind-waker-2d-water-shader-godot-4/
#include "res://view/sky_panorama.gdshaderinc"

group_uniforms Water;
// Le masque périodique pré-calcule les 75 cercles du shader d'origine.
uniform sampler2D water_pattern : filter_linear_mipmap, repeat_enable;
uniform float water_tile_size : hint_range(4.0, 60.0, 0.5) = 24.0;
uniform float water_distortion_speed : hint_range(0.0, 4.0, 0.05) = 3.0;
uniform float shore_wave_speed : hint_range(0.0, 1.0, 0.01) = 0.48;
uniform float water_reflection_strength : hint_range(0.0, 1.0, 0.01) = 0.90;
// Multiplicateurs du réglage Plage / Océan. Réflexion, vitesse,
// amplitude des rides et écume. La teinte vient des sommets de chaque bassin.
uniform vec4 caldera_water = vec4(0.79, 0.81, 0.91, 0.86);
uniform vec4 geode_water = vec4(1.0, 0.61, 0.69, 0.49);
uniform vec4 brine_water = vec4(0.52, 0.55, 0.56, 0.47);
uniform vec4 salt_sea_water = vec4(0.95, 1.0, 1.0, 1.0);
uniform vec4 harbor_water = vec4(0.94, 0.92, 0.95, 0.92);
uniform vec4 basin_water = vec4(0.71, 0.52, 0.74, 0.63);
uniform vec4 creek_water = vec4(0.81, 1.0, 1.0, 0.85);
uniform float geode_interior = 0.0;
uniform int harbor_count = 0;
uniform vec4 harbor_cranes[5];
uniform vec4 caldera_crater = vec4(0.0);
uniform vec4 solar_glint = vec4(0.0);
group_uniforms;

// Garder les deux éclairages du littoral et les mélanger à parts
// égales en eau douce, y compris au-delà des raccords de paysages.
vec2 water_light() {
	return sea_light.xy + vec2(0.5 * max(0.0, 1.0 - sea_light.x - sea_light.y));
}

// Le panorama actif est déjà en mémoire. La réflexion ne redessine pas la scène.
vec3 water_reflection(float strength, vec3 water, vec3 view_direction, vec2 ripples, float wave_shade, out vec3 radiance) {
	vec3 normal = normalize(vec3(0.27 * ripples.x, 1.0, 0.27 * ripples.y));
	vec3 ray = reflect(-view_direction, normal);
	ray.y = max(ray.y, 0.0);
	float procedural = procedural_sky_weight(panorama_weights);
	vec3 reflected = sky_gradient(ray.y) * procedural;
	if (procedural < 1.0) {
		reflected += sample_sky_panorama(ray, sky_elevations(ray), panorama_weights, 1.2);
	}
	radiance = vec3(0.0);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	{
		radiance = reflected;
		reflected = mix(12.92 * reflected, 1.055 * pow(reflected, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), reflected));
	}
#endif
	float grazing = 1.0 - clamp(view_direction.y, 0.0, 1.0);
	float fresnel = 0.24 + 0.74 * grazing * grazing;
	float reflection = strength * fresnel;
	// La part miroir du ciel ne dépend pas de l’éclairement diffus de l’eau.
	radiance *= reflection * (dot(water_light(), vec2(0.30, 0.21)));
	water = mix(water, reflected * vec3(0.88, 0.96, 1.0), reflection);
	if (solar_glint.w > 0.0) {
		// Les rides interrompent le reflet, étroit en azimut et étiré vers le premier plan.
		vec2 heading = solar_glint.xz / max(length(solar_glint.xz), 0.001);
		float across = abs(dot(ray.xz, vec2(-heading.y, heading.x)));
		float toward = smoothstep(0.30, 0.80, dot(ray.xz, heading));
		float width = 1.0 - smoothstep(0.025, 0.22, across);
		float lengthwise = 1.0 - smoothstep(0.04, 0.38, abs(ray.y - solar_glint.y));
		float glint = solar_glint.w * reflection * toward * width * lengthwise * mix(0.84, 0.32, wave_shade);
		water = mix(water, vec3(1.0, 0.76, 0.44), glint);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		radiance += vec3(1.0, 0.66, 0.31) * glint * water_light().x * smoothstep(0.35, 0.84, width);
#endif
	}
	return water;
}

float shore_foam(vec2 point, float distance, float pixel_width, float time) {
	float swell = sin(dot(point, vec2(0.27, 0.39)) - 0.65 * time);
	float ripples = sin(dot(point, vec2(-0.53, 0.76)) + 0.44 * time);
	float rim_width = 0.042 + 0.018 * swell + 0.009 * ripples;
	float rim = 1.0 - smoothstep(rim_width, rim_width + max(0.009, pixel_width), distance);

	// La phase décroît vers la rive. La variation latérale découpe chaque crête.
	float phase = distance * 1.75 + time * shore_wave_speed + 0.12 * swell + 0.045 * ripples;
	float crest_distance = abs(fract(phase + 0.5) - 0.5);
	float crest_width = 0.062 + 0.030 * ripples;
	float crest = 1.0 - smoothstep(crest_width, crest_width + max(0.015, 1.75 * pixel_width), crest_distance);
	crest *= smoothstep(-0.86, 0.32, swell + 0.37 * ripples);
	crest *= smoothstep(0.06, 0.21, distance) * (1.0 - smoothstep(0.50, 1.0, distance));
	crest *= 1.0 - smoothstep(0.035, 0.17, pixel_width);
	return max(0.91 * rim, 0.83 * crest);
}

// Ombre colorée et brisée du treillis, dans le repère du portique réel.
// Le mur du quai masque le bas de chaque pied.
float harbor_silhouette(vec2 point, float inland, float ripple) {
	float strength = 0.0;
	for (int i = 0; i < harbor_count; i++) {
		vec4 crane = harbor_cranes[i];
		vec2 local = point + vec2(0.0, course_paint_scroll) - crane.xy;
		float y = inland / crane.w;
		float z = dot(local, vec2(-sin(crane.z), cos(crane.z))) + 1.15 * ripple;
		float legs = abs(abs(z) - (4.4 - 3.2 * y)) - 0.75;
		float deck = max(abs(z) - 4.8, abs(y - 0.44) * 28.0 - 2.3);
		float jib = abs(z + 1.1 + (y - 0.5) * 10.0) - 1.15;
		float edge = min(deck, y < 0.46 ? legs : jib);
		strength = max(strength, (1.0 - smoothstep(-0.25, 0.92, edge)) * (1.0 - smoothstep(0.91, 1.0, y)));
	}
	return strength;
}

vec3 wind_waker_water(int profile, vec3 base, vec2 point, vec2 shore, float time, vec3 view_direction, out vec3 radiance) {
	// UV2.x suit Terrain.Water. Sous la voûte, le miroir des cristaux
	// remplace progressivement le ciel, sans couper les vagues ni les caustiques.
	vec4 settings = vec4(1.0);
	float tile = water_tile_size;
	if (profile == 1) {
		settings = caldera_water;
	} else if (profile == 2) {
		settings = geode_water;
		settings.x *= 1.0 - geode_interior;
	} else if (profile == 3) {
		settings = brine_water;
	} else if (profile == 4) {
		settings = salt_sea_water;
	} else if (profile == 5) {
		settings = harbor_water;
	} else if (profile == 6) {
		settings = basin_water;
		tile *= 0.14;
	} else if (profile == 7) {
		settings = creek_water;
		tile *= 0.28;
	}
	settings.xy *= vec2(water_reflection_strength, water_distortion_speed);
	float shore_distance = shore.y > 0.0 ? shore.x / shore.y : 1.0;
	float pixel_width = fwidth(shore_distance);
	// Les cellules et l'écume du large se fondent dans les hauts-fonds.
	float offshore = smoothstep(0.13, 0.98, shore_distance);
	vec3 shallows = mix(base, vec3(0.52, 0.81, 0.76), profile == 3 ? 0.09 : 0.35);

	vec2 uv = point / tile;
	float motion = time * settings.y;
	float d1 = uv.x + uv.y + 0.07 * motion;
	float d2 = 1.3 * (uv.x + uv.y + 0.25) + 0.5 * motion;
	vec2 distortion = 0.15 * vec2(sin(d1), cos(d1)) + 0.05 * vec2(sin(d2), cos(d2));
	float shade = texture(water_pattern, uv + distortion).r;
	float foam = texture(water_pattern, vec2(1.0) - uv - distortion.yx).r;
	vec3 foam_color = vec3(0.875, 0.988, 1.0);
	vec3 water = mix(shallows, base, offshore);
	water = mix(water, water * vec3(0.73, 0.85, 0.92), shade * offshore * settings.z);
	radiance = vec3(0.0);
	if (settings.x > 0.0) {
		water = water_reflection(min(1.0, settings.x), water, view_direction, distortion * settings.z * mix(0.65, 1.0, offshore), shade, radiance);
		radiance *= (0.4 + 0.6 * offshore) * (1.0 - 0.39 * foam);
	}
	// Conserver les couleurs voisines. Un point scintille brièvement dans quelques cellules.
	if (profile == 3 || profile == 4) {
		vec2 cell = floor(point / 9.0);
		vec2 local = abs(fract(point / 9.0) - 0.5);
		float pulse = sin(time * 2.4 + dot(cell, vec2(15.27, 21.08)));
		float gleam = smoothstep(0.975, 1.0, pulse) * (1.0 - smoothstep(0.0, 0.033, length(local)));
		radiance += reflected_energy((vec3(0.94, 0.96, 1.0) * gleam + base * 0.36) * (1.0 - 0.7 * night));
	} else if (profile == 5) {
		float wave = 0.39 * sin(1.7 * point.x + 1.13 * point.y + motion + 3.0 * shade)
			+ 0.27 * sin(point.y * 6.4 + 0.92 * motion + point.x);
		float crane = harbor_silhouette(point, shore.x, wave + distortion.y * 4.0) * settings.x;
		float gold = smoothstep(0.48, 0.94, foam) * (1.0 - shade) * (1.0 - crane);
		water = mix(water, vec3(0.35, 0.115, 0.17), crane * (0.37 + 0.20 * wave));
		vec3 light = mix(vec3(0.11, 0.23, 0.30), vec3(1.0, 0.57, 0.21), gold);
		radiance += reflected_energy(light * (0.25 + 0.18 * gold) * (1.0 - 0.77 * night));
	} else if (profile == 1) {
		// L’éclat du cratère se fragmente en traits le long de son azimut.
		vec3 eye = normalize(view_direction);
		vec2 toward = normalize(caldera_crater.xz - vec2(point.x, point.y + course_paint_scroll));
		float across = abs(dot(eye.xz, vec2(-toward.y, toward.x)) + 0.11 * distortion.x);
		float streak = 1.0 - smoothstep(0.006, 0.088, across);
		float ripple = sin(4.8 * point.y + 0.71 * point.x + 5.0 * distortion.y + motion
			+ 1.36 * sin(point.x * 2.2 + 0.68 * motion) + 2.1 * shade);
		float glow = streak * smoothstep(0.45, 0.93, -dot(eye.xz, toward)) * caldera_crater.w * settings.x;
		radiance += reflected_energy(vec3(0.97, 0.27, 0.09) * glow * (0.26 + 0.14 * ripple + 0.08 * shade));
		radiance += reflected_energy(vec3(0.04, 0.17, 0.22) * (1.0 - 0.48 * night));
	}

	float whitecaps = 0.67 - dot(water_light(), vec2(0.46, 0.53));
	water = mix(water, foam_color, whitecaps * settings.w * foam * offshore);
	if (shore_distance < 1.0) {
		water = mix(water, foam_color, 0.75 * settings.w * shore_foam(point, shore_distance, pixel_width, time));
	}
	return water;
}
