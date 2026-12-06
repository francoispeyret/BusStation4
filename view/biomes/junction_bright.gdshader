shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, fog_disabled;

uniform int finish = 0;
global uniform float course_paint_scroll;
global uniform float scenery_wind_time;

varying vec3 world_position;
varying vec3 crystal_position;
varying vec3 world_normal;

void vertex() {
	crystal_position = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	world_normal = NORMAL;
	vec2 forward = normalize(-MAIN_CAM_INV_VIEW_MATRIX[2].xz);
	float depth = max(0.0, dot(VERTEX.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz, forward) - 24.0);
	VERTEX.y -= 0.00095 * depth * depth;
	world_position = VERTEX;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	const vec3 light = normalize(vec3(0.58, 0.83, 0.65));
	float daylight = max(0.0, dot(normal, light));
	vec3 color = COLOR.rgb * (0.73 + 0.28 * daylight);
	if (finish != 0) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - world_position);
		vec3 bounce = reflect(-eye, normal);
		float sky = smoothstep(-0.31, 0.68, bounce.y);
		float horizon = 1.0 - smoothstep(0.045, 0.28, abs(bounce.y - 0.06));
		float view_edge = pow(1.0 - abs(dot(eye, normal)), 3.0);
		float ribbon = dot(crystal_position, vec3(0.19, 0.10, 0.17)) + 1.52 * bounce.x + 0.48 * bounce.y;
		vec3 spectrum = 0.66 + 0.34 * cos(6.283185 * (ribbon + vec3(0.0, 0.70, 0.36)));
		vec3 environment = mix(vec3(0.22, 0.52, 0.70), vec3(0.70, 0.85, 1.0), sky);
		float white_reflection = pow(max(0.0, dot(bounce, light)), 22.0);
		float shine = pow(max(0.0, sin(5.0 * ribbon + scenery_wind_time * 0.6)), 18.0);
		if (finish == 1) {
			color = mix(COLOR.rgb * (0.56 + 0.44 * daylight), environment, 0.4);
			color = mix(color, spectrum, 0.24 + 0.20 * horizon);
			color += (0.18 * view_edge + 0.33 * white_reflection + 0.13 * shine) * vec3(0.83, 0.95, 1.0);
		} else {
			// Un reflet de ciel clair et une ligne de lumière définissent le volume du verre.
			float sash = smoothstep(0.62, 0.93, sin(ribbon * 3.4 - 0.7 * bounce.z));
			color = mix(COLOR.rgb, environment, 0.24 + 0.14 * view_edge);
			color += (0.16 * sash + 0.15 * horizon + 0.25 * white_reflection) * vec3(1.0, 0.98, 0.88);
		}
	}
	color = clamp(color, 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? color : mix(color / 12.92, pow((color + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), color));
}
