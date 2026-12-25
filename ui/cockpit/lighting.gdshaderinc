#include "res://view/cloud_light.gdshaderinc"

global uniform vec3 cabin_direction;
global uniform vec3 cabin_sun;
global uniform vec3 cabin_ambient;
global uniform vec3 cabin_sky;
global uniform vec3 cabin_eye;
global uniform vec3 cabin_cloud;
global uniform float fixture_light;

varying vec3 daylight;

// Échantillon au siège. La pénombre des nuages fait au moins 14 m, bien plus
// que la largeur du bus. Pas de nouvelle carte d’ombres ni de lecture CPU.
vec3 direct_light() {
	float shade = projected_cloud_shadow(cabin_eye, cabin_cloud.xy);
	return cabin_sun * (1.0 - cabin_cloud.z * shade);
}
