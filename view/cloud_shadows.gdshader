shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never, blend_mul;

#include "res://view/cloud_light.gdshaderinc"

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.0;

const float CLOUD_FALLOFF_BEGIN = 80.0;
const float CLOUD_FALLOFF_END = 150.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	// La profondeur inversée vaut zéro pour les pixels du ciel.
	if (depth <= 0.0) {
		discard;
	}
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ndc.z = depth * 2.0 - 1.0;
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 receiver = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec2 from_camera = receiver.xz - INV_VIEW_MATRIX[3].xz;
	// La projection se fond avant les crêtes lointaines, calées sur le cadre de conduite.
	float reach = 1.0 - smoothstep(CLOUD_FALLOFF_BEGIN, CLOUD_FALLOFF_END, length(from_camera));
	if (reach <= 0.0) {
		discard;
	}
	// Projeter la lumière sur le relief avant la courbure visuelle de la piste.
	vec2 forward = -INV_VIEW_MATRIX[2].xz;
	forward /= max(length(forward), 0.0001);
	float beyond = max(0.0, dot(from_camera, forward) - 24.0);
	receiver.y += 0.00095 * beyond * beyond;
	float travel = max(CLOUD_LIGHT_HEIGHT - receiver.y, 0.0) / max(cloud_light_source.y, 0.14);
	vec2 cloud_xz = receiver.xz + cloud_light_source.xz * travel;
	float cloud = cloud_coverage(cloud_xz) * shadow_strength * reach;
	// La projection prend une teinte plus bleue à luminance d'atténuation comparable.
	vec3 shade = mix(vec3(0.370, 0.488, 0.840), vec3(0.290, 0.417, 0.800), cloud_light_weather.w);
	ALBEDO = mix(vec3(1.0), shade, cloud);
	ALPHA = 1.0;
}
