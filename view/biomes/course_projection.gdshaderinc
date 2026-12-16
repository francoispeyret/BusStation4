// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
global uniform vec4 landscape_haze;
// Début du voile et longueur d’atténuation, en mètres depuis la caméra.
global uniform vec2 landscape_haze_distances;
// Décor : début, longueur, opacité limite et densité de la nappe au sol.
global uniform vec4 scenery_haze;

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

// Distance après projection, hauteur avant courbure. La courbure de la route
// ne doit pas plonger les têtes et les toits lointains dans la brume basse.
vec4 scenery_fog(vec3 point, float elevation) {
	vec4 fog = depth_fog(point, scenery_haze.xyz);
	float mist = smoothstep(10.0, 125.0, length(point)) * (1.0 - smoothstep(0.0, 8.0, elevation));
	fog.a += (1.0 - fog.a) * mist * scenery_haze.w;
	return fog;
}
