shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform float shadow_map_size = 2048.0;

void vertex() {
	// Dans la passe d’ombre, le repère de vue est celui de la lumière.
	vec3 toward_light = INV_VIEW_MATRIX[2].xyz;
	// Décaler la profondeur sans déplacer le contour projeté de la caisse.
	float bias = mix(0.72, 0.19, smoothstep(0.12, 0.90, toward_light.y));
	float texel_width = 2.0 / (abs(PROJECTION_MATRIX[0][0]) * shadow_map_size);
	float texel_scale = clamp(texel_width / 0.079, 1.0, 2.0);
	float wide_bias = mix(0.83, 0.20, smoothstep(0.84, 1.0, toward_light.y)) * texel_scale;
	float grazing_bias = 0.26 / max(toward_light.y, 0.065);
	float upper_bias = min(3.6, max(wide_bias, grazing_bias));
	// Garder le décalage supplémentaire loin des roues et de l’ombre de contact.
	float upper = smoothstep(0.35, 1.35, VERTEX.y - MODEL_MATRIX[3].y);
	bias = mix(bias, max(bias, upper_bias), upper);
	VERTEX -= toward_light * bias;
}
