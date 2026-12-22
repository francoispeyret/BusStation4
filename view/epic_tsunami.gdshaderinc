vec3 tsunami_position(float lateral, float v, float seconds, float scale_height) {
	// Du ventre jusqu’aux deux lèvres, la section se redresse et s’enroule
	// vers le centre. La crête part de l’étrave puis s’évase dans le sillage.
	float u = abs(lateral);
	float z = mix(-10.0, 20.0, v);
	float span = 5.8 + 9.0 * v + 1.1 * sin(v * PI);
	float phase = z * 1.4 - seconds * 8.3 + lateral * 1.8;
	float crest = sin(phase) * 0.53 + sin(phase * 2.47 + v) * 0.32 + sin(phase * 4.47) * 0.15;
	float peak = smoothstep(0.0, 0.34, v) * (1.0 - smoothstep(0.36, 0.72, v));
	float height = (8.1 + 0.93 * crest) * peak * scale_height;
	float curl = max(0.0, u - 0.34) * 1.96 * PI;
	float x = min(u * 2.12, 0.72) + 0.32 * sin(curl);
	x = mix(u, x, smoothstep(0.05, 0.68, peak));
	float y = height * (0.50 - 0.50 * cos(curl));
	float wake = smoothstep(0.52, 0.93, v);
	x = x * span + u * crest * (0.28 + wake * 0.77) - u * wake * 3.1;
	float lip = smoothstep(0.74, 1.0, u);
	y += (0.25 + 0.10 * sin(z * 2.9 - seconds * 12.0 + x * 1.5));
	y += (0.32 * crest + 0.31 * sin(phase * 3.42)) * lip * peak;
	z += u * u * 3.5 + 0.11 * crest * u + wake * (1.3 * sin(18.0 * lateral - seconds * 5.2) - u * u * 2.3);
	return vec3(sign(lateral) * x, y, z);
}
