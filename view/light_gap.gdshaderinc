// Le pied et le volume d'une même trouée sont définis en mètres.
// xy = centre sur la route, z = rayon, w = fondu de portée.
global uniform vec4 light_gap_a;
global uniform vec4 light_gap_b;
global uniform vec4 light_gap_c;
// xy = pente vers le soleil, z = part de forêt, w = visibilité des trouées.
global uniform vec4 gap_projection;

vec2 gap_plane(vec3 point) {
	vec2 plane = point.xz - point.y * gap_projection.xy;
	return vec2(plane.x * 0.62, plane.y + 0.34 * plane.x);
}

// Sous les couronnes, un demi-angle de 22° élargit la pénombre jusqu'au sol.
float gap_spread(float height) {
	return gap_projection.z * clamp(12.0 - height, 0.0, 12.0) * tan(radians(22.0));
}

float ground_opening(vec2 point, vec4 gap, float spread) {
	vec2 d = point - gap_plane(vec3(gap.x, 0.0, gap.y));
	float radius = max(gap.z, 0.01);
	float core = mix(0.72, 0.28, gap_projection.z) * radius;
	return gap.w * (1.0 - smoothstep(core, 1.16 * radius + spread, length(d)));
}

float clearing(vec3 point) {
	if (gap_projection.w <= 0.001) {
		return 0.0;
	}
	vec2 plane = gap_plane(point);
	float spread = gap_spread(point.y);
	return gap_projection.w * (ground_opening(plane, light_gap_a, spread)
		+ ground_opening(plane, light_gap_b, spread) + ground_opening(plane, light_gap_c, spread));
}
