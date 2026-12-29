shader_type spatial;
render_mode cull_disabled, specular_disabled;

// Les deux modèles n'ont pas d'os dans les pattes ni dans la queue.
// Travailler dans le repère du corps avant sa rotation dans le saut.
uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic;
uniform bool snow;
uniform float motion;
uniform float phase;

void vertex() {
	if (snow) {
		// Détendre les jarrets vers l’arrière et replier les pattes avant.
		float front = smoothstep(4.78, 4.90, VERTEX.x + 0.16 * VERTEX.y);
		float feet = 1.0 - smoothstep(mix(2.7, 7.0, front), mix(6.5, 10.0, front), VERTEX.y);
		float angle = mix(-0.74, 0.72, front) * feet * motion * smoothstep(-12.0, -7.0, VERTEX.x);
		vec2 pivot = mix(vec2(-6.0, 1.5), vec2(6.0, 9.0), front);
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.xy = pivot + turn * (VERTEX.xy - pivot);
	} else {
		// La vague court de la base de la queue enroulée jusqu’au pinceau.
		float curl = smoothstep(-19.0, 9.0, VERTEX.x);
		float tail = curl * smoothstep(0.7, 6.5, VERTEX.z);
		float sweep = phase - 3.2 * curl + VERTEX.z * 0.09;
		VERTEX.y += tail * motion * (2.0 + 1.94 * sin(sweep));
		VERTEX.z += tail * motion * (2.7 + 3.6 * cos(sweep));
	}
}

void fragment() {
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	vec3 fur = texture(coat, UV).rgb;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 glow = snow ? vec3(0.13, 0.79, 1.0) : vec3(1.0, 0.41, 0.08);
	ALBEDO = fur * 0.84;
	EMISSION = fur * (snow ? vec3(0.13, 0.16, 0.29) : vec3(0.30, 0.23, 0.20));
	EMISSION += glow * (0.25 + 0.42 * motion) * edge;
	ROUGHNESS = 1.0;
}
