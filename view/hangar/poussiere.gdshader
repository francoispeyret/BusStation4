shader_type spatial;
render_mode world_vertex_coords, blend_add, cull_disabled, depth_draw_never,
		fog_disabled, ambient_light_disabled, specular_disabled;

varying float glint;

void vertex() {
	float t = TIME * (0.42 + INSTANCE_CUSTOM.x * 0.57) + INSTANCE_CUSTOM.y * TAU;
	vec3 drift = vec3(0.14 * sin(t), 0.18 * cos(0.6 * t), 0.055 * cos(t));
	// Déplacement en mètres, indépendant de la taille de chaque grain.
	VERTEX += drift;
	glint = (0.11 + 0.82 * INSTANCE_CUSTOM.z) * (0.62 + 0.38 * sin(t + INSTANCE_CUSTOM.w * TAU));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(1.0, 0.86, 0.58);
	EMISSION = ALBEDO * 0.18;
	ALPHA = glint * (1.0 - smoothstep(0.0, 1.0, dot(p, p)));
}

void light() {
	// Les faisceaux révèlent les grains sans les déplacer ni cumuler leurs éclats.
	float intensity = smoothstep(1.0, 12.0, LIGHT_COLOR.r * ATTENUATION);
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, ALBEDO * 0.82 * intensity);
}
