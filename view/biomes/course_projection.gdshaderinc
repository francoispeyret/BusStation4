// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
global uniform vec4 landscape_haze;
// Paramètres du brouillard natif de Godot : début, fin, courbe, opacité.
global uniform vec4 course_haze;

float course_drop(vec3 point, mat4 camera) {
	vec2 forward = normalize(-camera[2].xz);
	float depth = dot(point.xz - camera[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	return curvature * beyond * beyond;
}

// Même distance après courbure et même courbe que le brouillard natif.
// VERTEX est en espace caméra dans fragment(), y compris pour les géants.
vec4 course_fog(vec3 point) {
	float depth = smoothstep(course_haze.x, course_haze.y, length(point));
	return vec4(landscape_haze.rgb, course_haze.w * pow(depth, course_haze.z));
}
