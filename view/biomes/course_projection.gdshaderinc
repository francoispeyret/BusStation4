// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
global uniform vec4 landscape_haze;
// Début du voile et longueur d’atténuation, en mètres depuis la caméra.
global uniform vec2 landscape_haze_distances;

float course_drop(vec3 point, mat4 camera) {
	vec2 forward = normalize(-camera[2].xz);
	float depth = dot(point.xz - camera[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	return curvature * beyond * beyond;
}

vec4 depth_fog(vec3 point, vec3 profile) {
	float beyond = max(0.0, length(point) - profile.x);
	float haze = profile.z * (1.0 - exp(-beyond / profile.y));
	return vec4(landscape_haze.rgb, haze);
}

vec4 course_fog(vec3 point) {
	return depth_fog(point, vec3(landscape_haze_distances, landscape_haze.a));
}
