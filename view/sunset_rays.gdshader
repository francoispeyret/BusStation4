shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never, blend_add;

#include "res://view/paint_light.gdshaderinc"
#include "res://view/cloud_light.gdshaderinc"
#include "res://view/light_gap.gdshaderinc"
#include "res://view/biomes/course_projection.gdshaderinc"
global uniform vec4 land_light;
global uniform vec4 sky_light_mix;
uniform float scattering = 0.0;
uniform vec4 shaft_color : source_color = vec4(1.0, 0.89, 0.70, 1.0);
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sun_direction = vec3(0.0, 0.0, -1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

varying flat vec2 sun_uv;
varying flat float frame_fade;
varying flat float sun_radius;
varying flat vec3 gap_drop;

// En profondeur inversée, le ciel est à zéro, y compris en Compatibility.
const float SKY_DEPTH_THRESHOLD = 0.0000005;
const int RAY_SAMPLES = 12;
const vec2 DISK_TAPS[15] = {
	vec2(0.0), vec2(0.204, 0.000), vec2(-0.261, 0.239), vec2(0.040, -0.455),
	vec2(0.329, 0.429), vec2(-0.603, -0.107), vec2(0.571, -0.363),
	vec2(-0.191, 0.711), vec2(-0.364, -0.702), vec2(0.791, 0.289),
	vec2(-0.822, 0.339), vec2(0.396, -0.847), vec2(0.293, 0.934),
	vec2(0.0, 0.98), vec2(0.0, -0.98)
};

float open_sky(vec2 uv) {
	return 1.0 - step(SKY_DEPTH_THRESHOLD, textureLod(scene_depth, uv, 0.0).r);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	vec4 sun_view = VIEW_MATRIX * vec4(sun_direction, 0.0);
	vec4 sun_clip = PROJECTION_MATRIX * sun_view;
	sun_uv = 0.5 + 0.5 * sun_clip.xy / max(sun_clip.w, 0.001);
	vec2 edge = min(sun_uv, 1.0 - sun_uv);
	frame_fade = step(0.001, sun_clip.w) * smoothstep(0.0, 0.10, min(edge.x, edge.y));
	sun_radius = 0.014 * abs(PROJECTION_MATRIX[1][1]) / max(sun_clip.w, 0.001);
	// Abaisser chaque volume avec sa clairière. Un seul calcul pour tout l'écran.
	gap_drop = vec3(
		course_drop(vec3(light_gap_a.x, 0.0, light_gap_a.y), MAIN_CAM_INV_VIEW_MATRIX),
		course_drop(vec3(light_gap_b.x, 0.0, light_gap_b.y), MAIN_CAM_INV_VIEW_MATRIX),
		course_drop(vec3(light_gap_c.x, 0.0, light_gap_c.y), MAIN_CAM_INV_VIEW_MATRIX));
}

float sunset_glare(vec2 screen_uv, vec2 aspect) {
	vec2 offset = (screen_uv - sun_uv) * aspect;
	float radius = length(offset);
	if (frame_fade <= 0.0 || radius >= 0.68) {
		return 0.0;
	}
	// Répartir les mesures sur le disque pour fondre l'occlusion par le relief.
	vec2 disk = sun_radius / aspect;
	float source = 0.0;
	for (int i = 0; i < DISK_TAPS.length(); i++) {
		source += open_sky(sun_uv + disk * DISK_TAPS[i]);
	}
	source /= float(DISK_TAPS.length());
	if (source <= 0.0) {
		return 0.0;
	}
	// Les silhouettes interrompent les rayons qui pointent vers le soleil.
	float transmission = 0.0;
	for (int i = 0; i < RAY_SAMPLES; i++) {
		float progress = (float(i) + 0.5) / float(RAY_SAMPLES);
		transmission += open_sky(mix(screen_uv, sun_uv, progress));
	}
	transmission /= float(RAY_SAMPLES);
	float angle = atan(offset.y, offset.x + 0.00001);
	float spread = smoothstep(0.45, 0.98, cos(13.0 * angle + 0.55 * sin(5.0 * angle)));
	float streaks = smoothstep(0.58, 0.99, cos(23.0 * angle - 0.68 * sin(7.0 * angle)));
	float fan = 0.5 + 0.5 * cos(3.0 * angle + 0.9 * sin(2.0 * angle + 0.4));
	float reach = smoothstep(sun_radius, 2.8 * sun_radius, radius)
		* (1.0 - smoothstep(0.15, mix(0.33, 0.68, fan), radius));
	float shafts = (0.17 * spread + 0.065 * streaks) * reach * transmission * transmission;
	shafts *= mix(0.32, 1.0, open_sky(screen_uv));
	float glare = 0.34 * exp(-270.0 * radius * radius) + 0.13 * exp(-38.0 * radius * radius);
	glare *= 1.0 - smoothstep(0.27, 0.68, radius);
	return frame_fade * source * (0.45 * shafts + 0.62 * glare);
}

// Intégrer la lumière reçue entre la caméra et le premier objet opaque, sous les nuages.
float cloud_shafts(vec3 eye, vec3 ray, float reach) {
	const int SAMPLES = 6;
	float limit = min(reach, 175.0);
	if (ray.y > 0.001) {
		limit = min(limit, max(0.0, CLOUD_LIGHT_HEIGHT - eye.y) / ray.y);
	}
	float stride = limit / float(SAMPLES);
	float light = 0.0;
	vec2 slope = sun_direction.xz / max(sun_direction.y, 0.15);
	for (int i = 0; i < SAMPLES; i++) {
		float distance_along = (float(i) + 0.5) * stride;
		vec3 point = eye + ray * distance_along;
		vec2 on_cloud = point.xz + slope * (CLOUD_LIGHT_HEIGHT - point.y);
		float opening = 1.0 - cloud_coverage(on_cloud);
		float density = exp(-0.006 * distance_along - 0.012 * abs(point.y - 14.0));
		light += opening * density;
	}
	float forward = max(0.0, dot(ray, sun_direction));
	return light * stride * (0.0018 + 0.0025 * forward * forward);
}

// Intégration analytique de la corde dans le faisceau jusqu'au premier fragment opaque.
vec2 gap_ray(vec3 eye, vec3 ray, float reach, vec4 gap, float drop) {
	if (gap.w == 0.0) {
		return vec2(0.0);
	}
	vec2 p = gap_plane(eye - vec3(gap.x, -drop, gap.y));
	vec2 v = gap_plane(ray);
	float inverse = 1.0 / max(dot(v, v), 0.0001);
	float axis = -dot(p, v) * inverse;
	vec2 closest = p + axis * v;
	float half_length = sqrt(max(0.0, gap.z * gap.z - dot(closest, closest)) * inverse);
	float entry = max(0.0, axis - half_length);
	float exit_t = min(min(reach, 86.0), axis + half_length);
	float path = exit_t - entry;
	if (path <= 0.0) {
		return vec2(0.0);
	}
	// Échantillonner le segment visible, même lorsque son axe passe sous la route.
	float t = 0.5 * (entry + exit_t);
	float r = length(p + t * v) / gap.z;
	float height = eye.y + drop + t * ray.y;
	float window = smoothstep(0.0, 3.2, height) * (1.0 - smoothstep(12.0, 27.0, height));
	if (gap.w > 0.0) {
		float fade = smoothstep(0.0, 8.0, t) * (1.0 - smoothstep(38.0, 80.0, t));
		return vec2(window * fade * gap.w * canopy_light(closest, r) * min(path * 0.074, 0.94), 0.0);
	}
	// Les stries cuivrées de la mésa restent plus larges.
	float band = dot(closest, vec2(1.67, 0.73));
	float blade = 0.75 + 0.17 * sin(band) + 0.08 * sin(2.42 * band);
	float copper = window * (1.0 - smoothstep(42.0, 86.0, t)) * -gap.w * blade;
	return vec2(0.0, copper * min(path * 0.085, 1.0) * (1.0 - smoothstep(0.26, 1.0, r)));
}

void fragment() {
	vec3 light = vec3(0.0);
	if (scattering > 0.001) {
		float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth));
		vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(view.xyz);
		float reach = length(view.xyz) / max(view.w, 0.00001);
		light = shaft_color.rgb * scattering * cloud_shafts(CAMERA_POSITION_WORLD, ray, reach);
		// Masquer les trouées sur le ciel après le filtrage du bruit aux contours du décor.
		light *= step(SKY_DEPTH_THRESHOLD, depth) * 0.61;
		if (land_light.x + sky_light_mix.z > 0.001) {
			vec2 shaft = gap_ray(CAMERA_POSITION_WORLD, ray, reach, light_gap_a, gap_drop.x)
				+ gap_ray(CAMERA_POSITION_WORLD, ray, reach, light_gap_b, gap_drop.y)
				+ gap_ray(CAMERA_POSITION_WORLD, ray, reach, light_gap_c, gap_drop.z);
			shaft = min(shaft, vec2(0.86)) * scattering;
			light += shaft.x * vec3(0.31, 0.26, 0.158) + shaft.y * vec3(0.30, 0.084, 0.017);
		}
	}
	if (strength > 0.001) {
		float glare = sunset_glare(SCREEN_UV, vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0));
		if (glare > 0.0 && sun_direction.y > 0.045) {
			float rise = max(0.0, CLOUD_LIGHT_HEIGHT - CAMERA_POSITION_WORLD.y);
			vec2 disk_cloud = CAMERA_POSITION_WORLD.xz + sun_direction.xz * rise / sun_direction.y;
			glare *= 1.0 - 0.75 * smoothstep(0.045, 0.16, sun_direction.y) * cloud_coverage(disk_cloud);
		}
		light += vec3(1.0, 0.76, 0.46) * strength * glare;
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	light *= 1.23;
#endif
	ALBEDO = reflected_energy(light);
	ALPHA = 1.0;
}
