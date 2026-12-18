shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

#include "res://view/retroreflection.gdshaderinc"
uniform float weather_clock = 0.0;
uniform float gust_strength = 0.0;
uniform float opacity = 0.0;
uniform bool snowflakes = false;
uniform vec4 rain_color : source_color = vec4(0.72, 0.82, 0.90, 1.0);
uniform vec4 snow_color : source_color = vec4(0.88, 0.95, 1.0, 1.0);
varying float drop_alpha;

void vertex() {
	float speed = snowflakes ? mix(0.25, 0.42, INSTANCE_CUSTOM.g) : mix(0.38, 0.57, INSTANCE_CUSTOM.g);
	float age = INSTANCE_CUSTOM.r + weather_clock * speed;
	float fall = fract(age);
	float lane = fract(INSTANCE_CUSTOM.a + floor(age) * 0.618034);
	// La rafale traverse le champ par nappes. Sa vitesse incline les traînées
	// dans la direction du déplacement, sans modifier la durée de chute.
	float distance_m = length(MODEL_MATRIX[3].xz - CAMERA_POSITION_WORLD.xz);
	float phase = weather_clock * 1.35 - distance_m * 0.075 + lane * 0.32;
	float swell = weather_clock * 0.61 - distance_m * 0.035;
	float amplitude = gust_strength * (snowflakes ? 1.55 : 0.75);
	float drift = amplitude * (sin(phase) + 0.45 * sin(swell));
	float slope = amplitude * (1.35 * cos(phase) + 0.45 * 0.61 * cos(swell)) / (36.0 * speed);
	if (snowflakes) {
		float size_m = mix(0.06, 0.22, INSTANCE_CUSTOM.b * INSTANCE_CUSTOM.b);
		vec2 wind = normalize(vec2(0.94 * (1.0 + slope), -0.34));
		vec2 shape = mat2(wind, vec2(-wind.y, wind.x)) * (VERTEX.xy * size_m * vec2(2.6, 1.0));
		float eddy = sin(6.28318 * lane + weather_clock * 3.0);
		VERTEX.x = shape.x + (lane - 0.5) * 12.0 + (fall - 0.5) * 36.0 + 1.3 * eddy;
		VERTEX.y = shape.y + 17.0 - fall * 34.0 + 0.8 * eddy;
		VERTEX.z += (fall - 0.5) * 5.0;
	} else {
		float length_m = mix(0.40, 0.76, INSTANCE_CUSTOM.b);
		float along = VERTEX.y * length_m;
		VERTEX.x = VERTEX.x * mix(0.045, 0.085, INSTANCE_CUSTOM.a)
			+ (lane - 0.5) * 9.0 + (fall - 0.5) * 6.5 - along * (6.5 / 36.0 + slope);
		VERTEX.y = 14.0 - fall * 36.0 + along;
		VERTEX.z += (fall - 0.5) * 3.0 - along * (3.0 / 36.0);
	}
	VERTEX.x += drift;
	drop_alpha = mix(0.6, 1.0, INSTANCE_CUSTOM.b) * smoothstep(0.0, 0.04, fall)
		* (1.0 - smoothstep(0.96, 1.0, fall));
}

void fragment() {
	if (snowflakes) {
		ALBEDO = snow_color.rgb;
		ALPHA = opacity * drop_alpha * (1.0 - smoothstep(0.12, 0.5, length(UV - 0.5)));
	} else {
		float edge = 1.0 - smoothstep(0.20, 0.51, abs(UV.x - 0.5));
		float trail = smoothstep(0.0, 0.65, UV.y) * (1.0 - smoothstep(0.84, 1.0, UV.y));
		vec3 position = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float beam = reflected_headlights(position);
		ALBEDO = mix(rain_color.rgb, vec3(1.0, 0.81, 0.54), beam);
		ALPHA = opacity * drop_alpha * edge * trail * (0.78 + 1.35 * beam);
	}
}
