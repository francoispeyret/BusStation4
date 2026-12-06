shader_type spatial;
render_mode world_vertex_coords, cull_front, depth_draw_never, unshaded, fog_disabled, blend_premul_alpha;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform float rocket_power = 0.0;

vec4 unproject(vec2 uv, float depth, mat4 inv_projection) {
	vec3 ndc = vec3(uv * 2.0 - 1.0, depth);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ndc.z = depth * 2.0 - 1.0;
	#endif
	return inv_projection * vec4(ndc, 1.0);
}

void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	// Éclairage local de la tuyère dans un rayon de 8 m, sur la surface visible.
	vec4 view = unproject(SCREEN_UV, depth, INV_PROJECTION_MATRIX);
	vec3 receiver = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	vec3 to_light = MODEL_MATRIX[3].xyz - receiver;
	float distance2 = max(dot(to_light, to_light), 0.04);
	float cutoff = max(1.0 - pow(distance2 / 64.0, 2.0), 0.0);
	vec3 normal = cross(dFdx(receiver), dFdy(receiver));
	normal *= sign(dot(normal, INV_VIEW_MATRIX[3].xyz - receiver)) * inversesqrt(max(dot(normal, normal), 1e-16));
	float diffuse = max(dot(normal, to_light) * inversesqrt(distance2), 0.0);
	float spill = diffuse * cutoff * cutoff * pow(distance2, -0.625);
	ALBEDO = vec3(1.0, 0.49, 0.16) * (rocket_power * spill);
	ALPHA = 0.0;
	DEPTH = 1.0; // La lueur additive éclaire directement la surface visible.
}
