shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;
varying vec2 offset;
varying float energy;
varying float facing;
varying float span;

void vertex() {
	vec3 source = MODEL_MATRIX[3].xyz;
	float elevation = source.y;
	source.y -= course_drop(source, MAIN_CAM_INV_VIEW_MATRIX);
	vec3 origin = (VIEW_MATRIX * vec4(source, 1.0)).xyz;
	energy = smoothstep(0.01, 0.60, fixture_light) * (1.0 - scenery_fog(origin, elevation).a);

	// Projeter l’axe tournant sur le plan de la lanterne face au spectateur.
	// Le faisceau raccourcit de face, mais le halo reste rond et centré.
	vec3 eye = normalize(-origin);
	vec3 ray = mat3(VIEW_MATRIX) * normalize(MODEL_MATRIX[0].xyz - vec3(0.0, 0.06, 0.0));
	facing = dot(ray, eye);
	vec3 projected = ray - eye * facing;
	span = length(projected);
	vec3 along = span > 0.001 ? projected / span : vec3(1.0, 0.0, 0.0);
	vec3 across = cross(eye, along);
	offset = vec2(mix(-9.0, max(9.0, 52.0 * span), UV.x), (0.5 - UV.y) * 20.0);
	VERTEX = origin + eye * 2.65 + along * offset.x + across * offset.y;
}

void fragment() {
	float r2 = dot(offset, offset);
	float halo = 0.78 * exp(-0.15 * r2) + 0.24 * exp(-0.045 * r2);
	halo *= 1.0 + 0.7 * smoothstep(0.86, 1.0, facing);
	float reach = max(0.0, offset.x) / max(0.01, span);
	float spread = abs(offset.y) / (0.9 + reach * 0.17);
	float beam = smoothstep(1.2, 3.4, reach) * (1.0 - smoothstep(0.0, 52.0, reach));
	beam *= (1.0 - smoothstep(0.15, 1.0, spread)) * smoothstep(0.05, 0.35, span);
	beam *= 0.69 + 0.22 * facing;
	ALBEDO = mix(vec3(1.0, 0.44, 0.10), vec3(1.0, 0.82, 0.34), min(halo, 1.0));
	ALPHA = energy * (halo + beam);
}
