shader_type spatial;

uniform float lamps = 1.0;
uniform float night = 0.0;
uniform float damage = 0.0;
uniform float heat = 0.0;

void fragment() {
	// Les aplats sont stockés en sRGB pour garder les nuances du bleu nuit en 8 bits.
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float metal = UV.y;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint * mix(vec3(1.0), vec3(1.0, 0.13, 0.06), damage);
	METALLIC = metal;
	ROUGHNESS = 0.55 - 0.58 * metal;
	SPECULAR = 0.28;
	EMISSION = ALBEDO * (0.18 + 0.15 * night + UV.x * lamps);
	EMISSION += vec3(0.05, 0.10, 0.29) * (0.12 + 0.52 * rim) * (0.45 + night);
	EMISSION += vec3(1.0, 0.16, 0.025) * (damage * 0.62 + heat * (0.26 + rim));
}
