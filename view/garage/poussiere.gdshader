shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

varying float glint;

void vertex() {
	float t = TIME * (0.42 + INSTANCE_CUSTOM.x * 0.57) + INSTANCE_CUSTOM.y * TAU;
	vec3 drift = vec3(0.14 * sin(t), 0.18 * cos(0.6 * t), 0.055 * cos(t));
	// Déplacement en mètres, indépendant de la taille de chaque grain.
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0) + vec4(drift, 0.0));
	glint = (0.11 + 0.82 * INSTANCE_CUSTOM.z) * (0.62 + 0.38 * sin(t + INSTANCE_CUSTOM.w * TAU));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = vec3(1.0, 0.86, 0.58);
	ALPHA = glint * (1.0 - smoothstep(0.0, 1.0, dot(p, p)));
}
