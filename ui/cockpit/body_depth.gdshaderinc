global uniform vec3 cabin_direction;

// Convention commune aux occultants et aux récepteurs. La teinte la plus
// claire désigne la face la plus proche du soleil. Le fond libre vaut zéro.
float body_depth(vec3 position) {
	return .5 + dot(cabin_direction, position) / 24.0;
}
