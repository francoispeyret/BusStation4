shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

global uniform float scenery_wind_time;
global uniform float fixture_light;
uniform int kind = 0;
instance uniform float volcano_presence = 1.0;
varying float strength;
varying vec3 tint;

void vertex() {
	float t = INSTANCE_CUSTOM.x;
	float seed = INSTANCE_CUSTOM.y;
	float noise = INSTANCE_CUSTOM.z;
	float clock = scenery_wind_time;
	vec3 center = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	tint = mix(vec3(0.76, 0.77, 0.97), vec3(1.0, 0.89, 0.79), noise);
	if (kind < 2) {
		bool crater = kind == 1;
		float age = fract(t + seed + clock * (crater ? 0.065 : 0.185));
		float sway = sin(age * 8.5 - 1.27 * clock + seed * 6.28);
		float drift = age * (crater ? -0.75 : 0.28);
		float height = crater ? 66.0 : 11.5;
		center += height * vec3(drift + age * (0.13 * sway + 0.21 * (noise - 0.5)), age,
			0.10 * age * cos(6.28 * age + clock));
		size = height * (0.16 + age * (0.32 + 0.26 * noise)) * (crater ? 1.65 : 1.0);
		strength = (crater ? 0.40 : 0.36) * (1.0 - smoothstep(0.27, 1.0, age)) * smoothstep(0.0, 0.08, age);
		if (crater) {
			// Les volutes se superposent au-dessus du cratère.
			strength *= volcano_presence * volcano_presence;
			tint = mix(vec3(1.0, 0.49, 0.28), vec3(0.55, 0.47, 0.75), age);
		}
	} else {
		strength = kind == 2 ? 0.44 : 0.48 * (1.0 - t);
		size *= (kind == 2 ? 0.48 : 0.22) * (0.85 + noise * 0.33);
	}
	if (kind != 1) {
		center.y -= course_drop(center, MAIN_CAM_INV_VIEW_MATRIX);
	}
	float flutter = 0.25 * sin(clock + t * 31.4);
	vec2 p = mat2(vec2(cos(flutter), sin(flutter)), vec2(-sin(flutter), cos(flutter))) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * vec4(center, 1.0)).xyz + vec3(p * size, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float rim = length(p) + 0.046 * sin(11.0 * p.x + 5.0 * p.y);
	ALBEDO = pigment_rgb(tint * (1.0 - fixture_light * (kind == 1 ? 0.24 : 0.33)));
	ALPHA = strength * (1.0 - smoothstep(0.04, 0.99, rim));
	FOG = course_fog(VERTEX);
}
