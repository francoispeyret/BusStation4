// Les palettes des peintres et les couleurs de sommets sont en sRGB.
// Les textures et uniformes source_color sont déjà dans l’espace du moteur.
vec3 pigment_rgb(vec3 pigment) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return pigment;
#else
	return mix(pigment / 12.92, pow((pigment + 0.055) / 1.055, vec3(2.4)),
		step(vec3(0.04045), pigment));
#endif
}

// Les façades et les habitants traversent la même pénombre bleue avant l’aube.
vec3 predawn_shade(float predawn) {
	return mix(vec3(1.0), vec3(0.35, 0.48, 0.78), predawn);
}

vec3 predawn_bounce(float predawn) {
	return pigment_rgb(vec3(0.053, 0.065, 0.121)) * predawn;
}

// Une teinte moins saturée garde les facettes lisibles dans les ombres.
vec3 predawn_fill(float predawn) {
	return pigment_rgb(predawn_shade(0.5 * predawn) * (1.0 - 0.4 * predawn));
}

// Le pelage et les vêtements sont déjà dans l’espace du moteur. Atténuer aussi
// la lumière d’appoint qui, contrairement à l’albédo, ne reçoit pas les ombres.
void shade_inhabitant(float predawn, inout vec3 albedo, inout vec3 emission) {
	if (predawn > 0.0) {
		albedo *= pigment_rgb(predawn_shade(predawn));
		emission = emission * predawn_fill(predawn) + predawn_bounce(predawn);
	}
}

// Une contribution additive s’applique sur une surface déjà éclairée.
// Approximation quadratique du gain de luminance sur un fond sombre.
// Puissance et teinte restent couplées dans les parties faibles du faisceau.
vec3 reflected_energy(vec3 wash) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return wash;
#else
	return wash * (0.105 + 0.895 * min(wash, vec3(1.0)));
#endif
}
