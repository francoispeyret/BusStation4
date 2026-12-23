shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, fog_disabled, shadows_disabled, skip_vertex_transform;

uniform vec4 tint : source_color = vec4(1.0, 0.3, 0.02, 1.0);
uniform float aperture = 0.0;

void vertex() {
	// Disque perpendiculaire au regard, occulté par le relief et la carrosserie.
	VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float halo = pow(max(1.0 - r, 0.0), 2.7);
	float ray = (1.0 - smoothstep(0.0, 0.045, abs(p.y))) * pow(max(1.0 - abs(p.x), 0.0), 2.0);
	float ring = 1.0 - smoothstep(0.006, 0.03, abs(r - 0.41));
	ALBEDO = tint.rgb + vec3(0.5, 0.45, 0.25) * (1.0 - smoothstep(0.0, 0.18, r));
	ALPHA = tint.a * (halo + aperture * (0.25 * ring + 0.6 * ray));
}
