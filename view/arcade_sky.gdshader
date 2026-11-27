shader_type sky;

uniform vec4 horizon : source_color = vec4(1.0, 0.72, 0.49, 1.0);
uniform vec4 zenith : source_color = vec4(0.53, 0.64, 0.82, 1.0);
uniform vec3 sun_direction = vec3(0.1, 0.22, -0.97);
uniform vec3 moon_direction = vec3(-0.1, 0.25, -0.96);
uniform float night = 0.0;

void sky() {
	vec3 paint = mix(horizon.rgb, zenith.rgb, smoothstep(-0.04, 0.32, EYEDIR.y));
	float solar_radius = distance(EYEDIR, sun_direction);
	float moon_radius = distance(EYEDIR, moon_direction);
	paint = mix(paint, vec3(1.0, 0.75, 0.42), (1.0 - night) * 0.46 * (1.0 - smoothstep(0.026, 0.21, solar_radius)));
	paint = mix(paint, vec3(1.0, 0.94, 0.74), (1.0 - night) * (1.0 - smoothstep(0.025, 0.028, solar_radius)));
	paint = mix(paint, vec3(0.57, 0.69, 0.91), night * 0.24 * (1.0 - smoothstep(0.026, 0.16, moon_radius)));
	float crater = (1.0 - smoothstep(0.004, 0.008, distance(EYEDIR.xy - moon_direction.xy, vec2(-0.008, 0.007))));
	crater += (1.0 - smoothstep(0.003, 0.006, distance(EYEDIR.xy - moon_direction.xy, vec2(0.005, -0.011))));
	COLOR = mix(paint, vec3(0.89, 0.92, 1.0) - vec3(0.11, 0.10, 0.07)*crater, night*(1.0 - smoothstep(0.024, 0.027, moon_radius)));
}
