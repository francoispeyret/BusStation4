shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/epic_tsunami.gdshaderinc"

uniform float age;
uniform float power;
varying float shine;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float side = mod(float(INSTANCE_ID), 2.0) * 2.0 - 1.0;
	float t = fract(age * (1.25 + 0.58 * seed.w) + seed.x);
	float fade = smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.49, 1.0, t));
	if (INSTANCE_ID >= 544) {
		// Quelques bulles restent accrochées à la lèvre avant de s'en détacher.
		float u = 0.78 + 0.20 * seed.y;
		float v = 0.16 + 0.48 * t;
		vec3 lip = tsunami_position(side * u, v, age, 1.0);
		VERTEX = lip + VERTEX * (0.22 + seed.z * 0.54) * fade;
		shine = 0.33 + 0.38 * seed.y + 0.22 * NORMAL.y;
	} else {
		float dir = seed.y < 0.52 ? 1.0 : -1.0;
		float rise = 0.8 + 2.8 * seed.z;
		float width = mix(0.055, 0.31, seed.w * seed.w);
		vec3 origin = vec3(7.7, 7.2 - seed.y * 1.7, 2.8 + (seed.y - 0.5) * 8.0);
		vec3 velocity = vec3(dir * (2.4 + 3.9 * seed.z), 4.0 * rise, 3.6 + seed.y * 3.0);
		if (INSTANCE_ID >= 340) {
			origin = vec3(2.1, 0.2, -4.7 + 5.4 * seed.z);
			velocity = vec3(2.1 + 4.0 * seed.y, 2.1 * rise, 10.0 + 6.0 * seed.w);
		}
		float gravity = velocity.y + 2.9;
		vec3 center = origin + velocity * t - vec3(0.0, gravity * t * t, 0.0);
		vec3 tangent = normalize(velocity - vec3(0.0, 2.0 * gravity * t, 0.0));
		vec3 drop = VERTEX + tangent * dot(VERTEX, tangent) * 0.82;
		VERTEX = (center + drop * (width * fade)) * vec3(side, 1.0, 1.0);
		shine = seed.z * 0.5 + 0.5 * fade;
	}
	VERTEX *= power;
	VERTEX.y -= course_drop((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	ALBEDO = mix(vec3(0.07, 0.62, 0.99), vec3(1.58), shine);
}
