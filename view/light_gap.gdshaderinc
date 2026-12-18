// Le pied et le volume d'une même trouée sont définis en mètres.
// xy = centre sur la route, z = rayon, w = intensité après fondu (+ forêt, − mésa).
global uniform vec4 light_gap_a;
global uniform vec4 light_gap_b;
global uniform vec4 light_gap_c;
global uniform vec2 gap_axis;

vec2 gap_plane(vec3 point) {
	vec2 plane = point.xz - point.y * gap_axis;
	return vec2(plane.x * 0.62, plane.y + 0.34 * plane.x);
}

// Même pénombre et mêmes éclaircies entre les branches dans l'air et au sol.
// Les ondulations sont fixes dans le repère de la trouée.
float canopy_light(vec2 d, float r) {
	float branch = sin(dot(d, vec2(2.08, 0.61)) + 0.48 * sin(d.y * 1.36));
	float leaves = sin(dot(d, vec2(5.2, 1.15)) + 0.65 * branch);
	float veil = 1.0 - smoothstep(0.04, 1.0, r);
	return veil * (0.62 + 0.24 * branch + 0.14 * leaves);
}

vec2 ground_opening(vec2 point, vec4 gap) {
	if (gap.w == 0.0) {
		return vec2(0.0);
	}
	vec2 d = point - gap_plane(vec3(gap.x, 0.0, gap.y));
	float r = length(d) / gap.z;
	if (gap.w > 0.0) {
		return vec2(r < 1.0 ? gap.w * canopy_light(d, r) : 0.0, 0.0);
	}
	return vec2(0.0, -gap.w * (1.0 - smoothstep(0.72, 1.16, r)));
}

vec2 clearing(vec3 point) {
	vec2 plane = gap_plane(point);
	return ground_opening(plane, light_gap_a) + ground_opening(plane, light_gap_b)
		+ ground_opening(plane, light_gap_c);
}
