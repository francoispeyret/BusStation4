shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

#include "res://view/giants/water_drops.gdshaderinc"

uniform vec3 plant;
uniform float fall_time;
uniform float splash_time;
uniform int streams;
// Pour chacun des 32 lâchers, origine et âge puis axes X et Z des narines.
uniform vec4 spouts[96];

void vertex() {
	int slot = 3 * (INSTANCE_ID / streams);
	float age = spouts[slot].w;
	vec3 direction = vec3(INSTANCE_CUSTOM.x, 0.0, INSTANCE_CUSTOM.y);
	vec3 impact = plant + direction * INSTANCE_CUSTOM.z;
	float diameter = INSTANCE_CUSTOM.w;
	float stretch = 1.0;
	vec3 point;
	if (age < fall_time) {
		float nostril = (INSTANCE_ID % 2 == 0) ? -0.38 : 0.38;
		vec3 origin = spouts[slot].xyz + spouts[slot + 1].xyz * (0.22 * direction.x)
			+ spouts[slot + 2].xyz * (0.22 * direction.z + nostril);
		point = mix(origin, impact, age / fall_time);
		point.y += 4.905 * age * (fall_time - age);
		stretch = 1.83 + 0.76 * direction.z + 2.7 * (1.0 - smoothstep(0.0, 0.62, age));
	} else {
		float bounce = (age - fall_time) / splash_time;
		point = impact + direction * bounce * 1.12;
		point.y += 4.905 * splash_time * splash_time * bounce * (1.0 - bounce);
		diameter *= 1.0 - bounce;
	}
	point += VERTEX * vec3(1.0, stretch, 1.0) * diameter;
	vec3 world = (MODEL_MATRIX * vec4(point, 1.0)).xyz;
	VERTEX = drop_view(world, MAIN_CAM_INV_VIEW_MATRIX, VIEW_MATRIX);
	COLOR = vec4(0.69, 0.90, 1.0, 0.84);
}
