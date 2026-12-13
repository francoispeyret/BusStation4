#include "res://view/oil_brush.gdshaderinc"
#include "res://view/retroreflection.gdshaderinc"
#include "res://view/biomes/wind_waker_water.gdshaderinc"

#include "res://view/biomes/course_projection.gdshaderinc"

uniform bool luminous = false;
// Les signaux de circulation et panneaux de service restent lisibles en plein jour.
uniform bool always_lit = false;
uniform bool window_glass = false;
global uniform float fixture_light;
global uniform float course_paint_scroll;
global uniform float scenery_wind_time;
varying vec3 world_position;
varying vec3 pigment_position;
varying flat float signal_power;

float pigment_hash(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float pigment_noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 f = fract(point);
	vec2 blend = f * f * (3.0 - 2.0 * f);
	float a = pigment_hash(cell);
	float b = pigment_hash(cell + vec2(1.0, 0.0));
	float c = pigment_hash(cell + vec2(0.0, 1.0));
	float d = pigment_hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}

// Fondre les détails dès qu'ils deviennent plus petits que le pixel.
float pigment_coverage(vec2 point) {
	vec2 footprint = fwidth(point);
	return 1.0 - smoothstep(0.32, 1.05, max(footprint.x, footprint.y));
}

vec3 painted_surface(vec3 base, vec3 point, float surface) {
	vec2 fibers = vec2(point.x + 0.52 * point.y, point.z + 0.51 * point.y - 0.26 * point.x);
	vec2 grain = fibers * vec2(7.5, 10.5);
	float tooth = (pigment_noise(grain) - 0.5) * pigment_coverage(grain);
	vec2 washes = fibers * vec2(0.16, 0.46);
	float brush = (pigment_noise(washes) - 0.5) * pigment_coverage(washes);
	float spread = surface < 0.8 ? 0.25 : 0.09;
	return base * (1.0 + spread * (brush + 0.46 * tooth)) + brush * spread * vec3(0.055, 0.016, -0.024);
}

void vertex() {
	signal_power = 1.0;
	if (abs(UV.y - 7.0) < 0.25) {
		// Les deux côtés du même carrefour suivent le temps de course et le même îlot.
		float block = floor((course_paint_scroll - MODEL_MATRIX[3].z) / 72.0);
		float phase = mod(scenery_wind_time + block * 3.0, 24.0);
		float channel = phase < 15.0 ? 2.0 : (phase < 18.0 ? 1.0 : 0.0);
		signal_power = abs(UV.x - channel) < 0.25 ? 1.0 : 0.035;
	}
	if (abs(UV.y - 6.0) < 0.25 && UV.x > 0.0) {
		vec2 root = MODEL_MATRIX[3].xz - vec2(0.0, course_paint_scroll);
		float bend = sin(1.75 * scenery_wind_time + dot(root, vec2(0.18, 0.11)));
		float gust = sin(0.47 * scenery_wind_time + dot(root, vec2(0.052, -0.07)));
		VERTEX.xz += UV.x * (vec2(0.68, 0.39) * bend + vec2(0.34, -0.48) * gust);
	}
	// La route défile autour du bus ; le pigment reste fixé à sa position sur le parcours.
	pigment_position = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
	world_position = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	if (!luminous) {
		// Alpha code le type de pigment sur le maillage opaque.
		if (COLOR.a < 0.4) {
			vec3 view_direction = normalize(CAMERA_POSITION_WORLD - world_position);
			paint = wind_waker_water(paint, pigment_position.xz, UV, scenery_wind_time, view_direction, OUTPUT_IS_SRGB);
		} else if (abs(COLOR.a - 0.72) < 0.04) {
			paint = painted_oil(paint, UV2);
			if (UV.y > 10.5 && UV.y < 12.5) {
				// Prolonger la teinte de la chaussée sous l'accotement peint.
				vec3 asphalt = (UV.y > 11.5 ? vec3(87.0, 100.0, 117.0) : vec3(83.0, 83.0, 102.0)) / 255.0;
				vec3 road = painted_surface(asphalt, pigment_position, 1.0);
				paint = mix(road, paint, smoothstep(0.0, 1.0, UV.x));
			}
		} else {
			paint = painted_surface(paint, pigment_position, COLOR.a);
		}
		paint = clamp(paint, 0.0, 1.0);
	}
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ROUGHNESS = 1.0;
	#ifdef ROAD_REFLECTIONS
	// Compléter le panorama peint avec le reflet des objets visibles sur l'eau.
	if (COLOR.a < 0.4) {
		ROUGHNESS = 0.29;
		SPECULAR = 0.70;
	} else if (road_wetness > 0.0 && COLOR.a > 0.95 && abs(pigment_position.y) < 0.01) {
		// Le bitume est au niveau zéro avant courbure. Préserver les marquages surélevés.
		float puddle = smoothstep(0.20, 0.78, pigment_noise(pigment_position.xz * vec2(0.68, 0.36)));
		float wet = road_wetness * (1.0 - smoothstep(32.0, 70.0, length(VERTEX)));
		ROUGHNESS = mix(1.0, mix(0.44, 0.13, puddle), wet);
		SPECULAR = mix(0.5, 0.92, wet);
		paint *= 1.0 - 0.16 * wet;
	}
	#endif
	float lamp = luminous ? (always_lit ? 1.0 : fixture_light) : 0.0;
	if (abs(UV.y - 9.0) < 0.25) {
		lamp = 0.43 * reflected_headlights(world_position);
	} else if (luminous && abs(UV.y - 8.0) < 0.25) {
		lamp = reflected_headlights(world_position);
	}
	vec3 pane = OUTPUT_IS_SRGB ? vec3(0.32, 0.46, 0.50) : vec3(0.084, 0.18, 0.214);
	bool pane_uv = UV.y >= 15.99 && UV.y <= 17.01;
	ALBEDO = (window_glass || pane_uv ? mix(pane, paint, 0.17) : paint) * (1.0 - lamp);
	vec3 light = paint;
	if (pane_uv) {
		vec2 uv = UV - vec2(0.0, 16.0);
		float footprint = max(fwidth(uv.x), 0.001);
		float mullion = (1.0 - smoothstep(0.012, 0.018 + footprint, abs(uv.x - 0.49)))
			* (1.0 - smoothstep(0.05, 0.24, footprint));
		light *= mix(vec3(1.0, 0.96, 0.86), vec3(0.72, 0.68, 0.67), smoothstep(0.52, 1.0, uv.y));
		light *= 1.0 - 0.70 * mullion;
	}
	#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	// En HDR, seules les sources lumineuses doivent dépasser le seuil de diffusion.
	if (luminous) {
		light *= window_glass ? 1.55 : 2.0;
	}
	#endif
	EMISSION = light * lamp * signal_power;
	FOG = course_fog(VERTEX);
}
