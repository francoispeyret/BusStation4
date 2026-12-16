// La projection et les passes d'ombres doivent utiliser la même caméra de jeu.
uniform float curvature = 0.00095;
global uniform vec4 landscape_haze;
// Paramètres du brouillard natif de Godot : début, fin, courbe, opacité.
global uniform vec4 road_haze;
// Décor : début, longueur, opacité limite et densité de la nappe au sol.
global uniform vec4 scenery_haze;
global uniform float forest_fog_blend;

float course_drop(vec3 point, mat4 camera) {
	vec2 forward = normalize(-camera[2].xz);
	float depth = dot(point.xz - camera[3].xz, forward);
	float beyond = max(0.0, depth - 24.0);
	return curvature * beyond * beyond;
}

// Écrire FOG remplace le brouillard natif pour tout le matériau, y compris
// les triangles du bitume qui partagent le shader du terrain.
vec4 course_fog(vec3 point) {
	float depth = smoothstep(road_haze.x, road_haze.y, length(point));
	return vec4(landscape_haze.rgb, road_haze.w * pow(depth, road_haze.z));
}

// Distance après projection, hauteur avant courbure. La courbure de la route
// ne doit pas plonger les têtes et les toits lointains dans la brume basse.
vec4 scenery_fog(vec3 point, float elevation) {
	// Sous les sapins, conserver une seule couche jusque sur les accotements.
	if (forest_fog_blend >= 1.0) {
		return course_fog(point);
	}
	float distance_m = length(point);
	float beyond = max(0.0, distance_m - scenery_haze.x);
	float haze = scenery_haze.z * (1.0 - exp(-beyond / scenery_haze.y));
	float mist = smoothstep(10.0, 125.0, distance_m) * (1.0 - smoothstep(0.0, 8.0, elevation));
	haze += (1.0 - haze) * mist * scenery_haze.w;
	if (forest_fog_blend > 0.0) {
		haze = mix(haze, course_fog(point).a, forest_fog_blend);
	}
	return vec4(landscape_haze.rgb, haze);
}
