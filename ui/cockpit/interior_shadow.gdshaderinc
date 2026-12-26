uniform sampler2D interior_map : source_color, filter_linear, repeat_disable;

// La composante diffuse revient du côté du conducteur. Sa direction suit
// l’azimut et la hauteur du soleil, avec une part de lumière du ciel.
vec3 interior_projection(vec3 position) {
	vec2 plane = bounce_plane(position);
	return vec3(plane / vec2(20.0, -12.5) + .5, position.z);
}

float interior_shadow(vec3 receiver) {
	// Comparaisons de profondeur en unités du modèle. La marge laisse libres
	// les reliefs très fins de la sérigraphie et les graduations.
	vec2 step_uv = 1.0 / vec2(textureSize(interior_map, 0));
	float blocked = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 uv = receiver.xy + vec2(float(x), float(y)) * step_uv * 1.6;
			float depth = texture(interior_map, uv).g;
#ifdef DECODE_DEPTH
			depth = pow((depth + .055) / 1.055, 2.4);
#endif
			float gap = 8.0 * depth - receiver.z;
			float weight = float((2 - abs(x)) * (2 - abs(y)));
			blocked += weight * smoothstep(.042, .12, gap) * (1.0 - smoothstep(1.3, 2.8, gap));
		}
	}
	return blocked / 16.0;
}
