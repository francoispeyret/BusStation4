shader_type spatial;

uniform float fill_light = 0.21;
uniform float damage = 0.0;

void fragment() {
	// Le GLB donne en couleurs linéaires la laque, les lettres noires et les facettes.
	// Retenir la couleur de chaque sommet, même dans l'ombre des immeubles.
	vec3 tint = COLOR.rgb * mix(vec3(1.0), vec3(1.0, 0.025, 0.035), damage);
	ALBEDO = OUTPUT_IS_SRGB ? pow(tint, vec3(1.0 / 2.2)) : tint;
	EMISSION = ALBEDO * (fill_light + 0.62 * damage);
	ROUGHNESS = 0.52;
	SPECULAR = 0.30;
}
