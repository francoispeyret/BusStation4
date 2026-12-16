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
