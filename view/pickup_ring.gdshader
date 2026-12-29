shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 tint : source_color;
uniform bool charged = false;
uniform float strength = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = max(fwidth(r) * 0.6, 0.003);
	float angle = atan(p.y, p.x + 0.00001);
	float distance_to_ring = abs(r - 0.74);
	float rim = 1.0 - smoothstep(0.026 - aa, 0.026 + aa, distance_to_ring);
	float glow = 1.0 - smoothstep(0.0, 0.24, distance_to_ring);
	float arcs = smoothstep(0.25, 0.45, cos(angle * 3.0));
	float inner = arcs * (1.0 - smoothstep(0.0, 0.045 + aa, abs(r - 0.59)));
	// Sur les versions renforcées, six éclats blancs tournent avec la couronne.
	float flare = 0.0;
	if (charged) {
		float ray = abs(sin(3.0 * angle)) * 0.40;
		flare = 1.0 - smoothstep(0.0, 0.18 + aa, ray + distance_to_ring);
	}
	ALBEDO = tint * (rim + 0.46 * glow * glow + 0.68 * inner) + vec3(1.7 * flare);
	ALPHA = strength;
}
