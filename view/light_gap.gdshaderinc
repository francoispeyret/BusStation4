// Le pied et le volume d'une même trouée sont définis en mètres.
// xy = centre sur la route, z = rayon, w = fondu de portée.
global uniform vec4 light_gap_a;
global uniform vec4 light_gap_b;
global uniform vec4 light_gap_c;
global uniform vec2 gap_axis;

vec2 gap_plane(vec3 point) {
	vec2 plane = point.xz - point.y * gap_axis;
	return vec2(plane.x * 0.62, plane.y + 0.34 * plane.x);
}

float ground_opening(vec2 point, vec4 gap) {
	vec2 d = point - gap_plane(vec3(gap.x, 0.0, gap.y));
	float r = length(d) / max(gap.z, 0.01);
	return gap.w * (1.0 - smoothstep(0.72, 1.16, r));
}

float clearing(vec3 point) {
	vec2 plane = gap_plane(point);
	return ground_opening(plane, light_gap_a) + ground_opening(plane, light_gap_b)
		+ ground_opening(plane, light_gap_c);
}
