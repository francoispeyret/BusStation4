shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_add;

varying float distance_along;

void vertex() {
	distance_along = 0.5 - VERTEX.y / 21.0;
}

void fragment() {
	float taper = 1.0 - smoothstep(0.06, 1.0, distance_along);
	float soft_edge = smoothstep(0.0, 0.48, abs(dot(VIEW, NORMAL)));
	ALBEDO = vec3(0.82, 0.91, 1.0);
	ALPHA = 0.18 * taper * soft_edge;
}
