shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float elapsed : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float aa = max(fwidth(radius) * 0.5, 0.002);
	float edge = abs(radius - 0.725);
	float ring = 1.0 - smoothstep(0.095 - aa, 0.095 + aa, edge);
	// La portion éteinte grandit dans le sens horaire pendant le sort actif.
	float angle = fract(atan(p.x, -p.y + 0.00001) / TAU + 1.0);
	float lit = step(elapsed, angle) * (1.0 - step(fill, angle));
	float highlight = 1.0 - smoothstep(0.0, 0.065, edge);
	ALBEDO = mix(vec3(0.03, 0.05, 0.07), tint * 1.2 + vec3(0.35 * highlight), lit);
	ALPHA = max(ring, 0.3 * lit * (1.0 - smoothstep(0.0, 0.27, edge)));
}
