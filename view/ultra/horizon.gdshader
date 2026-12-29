shader_type sky;

// Les peintures du jeu gardent leur propre exposition, indépendamment
// du cycle de la course, même dans un tunnel ou sous l’orage.
uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 haze : source_color;
uniform bool night;

void sky() {
	vec3 d = EYEDIR;
	float azimuth = atan(d.x, -d.z);
	float u = 0.5 + (azimuth + 0.58 * sin(azimuth)) / TAU;
	float altitude = max(d.y, 0.0);
	float v = night ? 0.98 - 1.41 * altitude : 0.55 * (1.0 - altitude / mix(0.13, 1.0, altitude));
	// Aux deux bords du panorama, masquer la couture par un reflet.
	float seam = smoothstep(0.0, 0.05, min(u, 1.0 - u));
	vec3 pigment = textureLod(paint, vec2(u, v), 0.0).rgb;
	pigment = mix(textureLod(paint, vec2(1.0-u, v), 0.0).rgb, pigment, 0.5 + 0.5 * seam);
	if (night) {
		pigment = mix(pigment * 1.8, vec3(0.012, 0.018, 0.066), smoothstep(0.56, 0.75, altitude));
		vec3 cell = d * 90.0;
		vec3 p = floor(cell);
		float k = fract(sin(dot(p, vec3(91.4, 33.137, 17.784))) * 3193.21);
		float star = 1.0 - smoothstep(0.0, 0.11, length(fract(cell) - 0.5));
		pigment += star * smoothstep(0.66, 0.99, k) * 2.8;
	}
	COLOR = mix(haze, pigment, smoothstep(-0.025, 0.12, d.y));
}
