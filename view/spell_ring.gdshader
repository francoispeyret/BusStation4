shader_type spatial;

uniform vec3 tint : source_color = vec3(1.0);
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float elapsed : hint_range(0.0, 1.0) = 0.0;
varying vec3 local;
varying flat float top;

void vertex() {
	local = VERTEX;
	top = NORMAL.y;
}

void fragment() {
	vec2 p = local.xz;
	float radius = length(p);
	float aa = max(fwidth(radius) * 0.5, 0.002);
	// Le filet doré court sur le flanc et sur le rebord du plateau bleu nuit.
	float rim = top > 0.5 ? 1.0 - smoothstep(0.036 - aa, 0.036 + aa, abs(radius - 0.9))
		: step(0.0, local.y) * step(local.y, 0.046);
	vec3 enamel = mix(vec3(0.008, 0.014, 0.03), vec3(0.008, 0.061, 0.11), step(radius, 0.82));
	ALBEDO = mix(enamel, vec3(1.0, 0.45, 0.045), rim);
	ROUGHNESS = 0.5;

	float edge = abs(radius - 0.725);
	float ring = 1.0 - smoothstep(0.095 - aa, 0.095 + aa, edge);
	// La portion éteinte grandit dans le sens horaire pendant le sort actif.
	float angle = fract(atan(p.x, -p.y + 0.00001) / TAU + 1.0);
	float lit = step(elapsed, angle) * (1.0 - step(fill, angle));
	float highlight = 1.0 - smoothstep(0.0, 0.065, edge);
	float glow = max(ring, 0.3 * (1.0 - smoothstep(0.0, 0.27, edge)));
	EMISSION = max(top, 0.0) * glow * lit * (tint * 1.2 + vec3(0.35 * highlight));
}
