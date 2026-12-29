shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform float pull;
uniform float strength;
uniform bool charged;

varying vec2 radial;

void vertex() {
	// La projection de la direction radiale suit la perspective de la chaussée.
	vec4 center = PROJECTION_MATRIX * MODELVIEW_MATRIX[3];
	vec4 point = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	radial = point.xy * center.w - center.xy * point.w;
}

void fragment() {
	// Une crête transparente, suivie d'un creux de signe opposé. En dehors de
	// cette bande ne pas rééchantillonner le décor ni masquer les autres sorts.
	float distance_to_ring = length(UV * 2.0 - 1.0) - 0.90 * (1.0 - pull);
	float band = 1.0 - smoothstep(0.012, 0.10, abs(distance_to_ring));
	if (band < 0.001) {
		discard;
	}
	float wave = sin(40.0 * distance_to_ring) * band;
	vec2 direction = radial / max(length(radial), 0.0001);
	vec2 shift = direction * wave * (charged ? 0.016 : 0.011);
	vec3 bent = texture(scene_color, SCREEN_UV + shift).rgb;
	float rim = 1.0 - smoothstep(0.0, 0.012, abs(distance_to_ring));
	vec3 glint = charged ? mix(vec3(0.10, 0.80, 1.0), vec3(1.0, 0.49, 0.08), UV.x)
		: vec3(0.12, 0.74, 0.98);
	ALBEDO = bent + glint * (0.32 * rim);
	ALPHA = strength * band * smoothstep(0.0, 0.04, pull) * (1.0 - smoothstep(0.86, 1.0, pull));
}
