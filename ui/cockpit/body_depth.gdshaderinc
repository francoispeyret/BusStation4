global uniform vec3 cabin_direction;

// Les deux glissières sont derrière les bords de la console. L’ouverture
// du bas s’arrête avant Quitter, y compris dans la passe d’ombres.
float strip_margin(vec2 position) {
	float right = position.y > -3.08 ? 7.97 : 6.74;
	return min(position.x + .22, right - position.x);
}

// Convention commune aux occultants et aux récepteurs. La teinte la plus
// claire désigne la face la plus proche du soleil. Le fond libre vaut zéro.
float body_depth(vec3 position) {
	return .5 + dot(cabin_direction, position) / 24.0;
}

// Projection oblique sur un plan parallèle à la console. L’axe Z positif
// pointe vers le conducteur, les deux autres axes gardent le cap du soleil.
vec2 bounce_plane(vec3 position) {
	vec2 slope = cabin_direction.xy * .98 + vec2(.0, .18);
	return position.xy - (position.z - 1.0) * slope;
}
