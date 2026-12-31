shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;

uniform float flight_clock = 0.0;

void vertex() {
	// Données de lancement transmises par ShoulderSpray._upload. Le parent
	// apporte la translation de la route et le décalage du second bus.
	vec3 shape = MODEL_MATRIX[0].xyz;
	vec3 velocity = vec3(MODEL_MATRIX[1].z, MODEL_MATRIX[1].y, MODEL_MATRIX[3].y);
	float age = max(0.0, flight_clock - MODEL_MATRIX[2].z);
	float life = (velocity.y + sqrt(velocity.y * velocity.y + 1.96)) / 9.8;
	vec3 center = vec3(MODEL_MATRIX[3].x, 0.10, MODEL_MATRIX[3].z) + velocity * age;
	center.y -= 4.9 * age * age;

	vec3 right = MAIN_CAM_INV_VIEW_MATRIX[0].xyz;
	vec3 up = vec3(0.0, 1.0, 0.0);
	float size = shape.x * clamp(3.0 * (1.0 - age / life), 0.0, 1.0);
	float tilt = shape.y + shape.z * age;
	vec3 offset = right * VERTEX.x + (up + right * tilt) * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(center + size * offset, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * cross(right, up));
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)),
			COLOR.rgb * (1.0 / 12.92), lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
