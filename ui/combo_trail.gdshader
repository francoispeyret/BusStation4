shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform vec4 flame_edge_color : source_color = vec4(0.50, 0.04, 0.10, 1.0);
uniform vec4 flame_color : source_color = vec4(0.81, 0.24, 0.12, 1.0);
uniform vec4 flame_core_color : source_color = vec4(0.92, 0.68, 0.40, 1.0);
uniform float trail_time = 0.0;
uniform float energy : hint_range(0.0, 1.0) = 0.0;
uniform float surge : hint_range(0.0, 1.0) = 0.0;

// Chaque langue s'affine dans le sens du flux. Les trois couches donnent
// le halo, la silhouette et le cœur plus clair de la flamme.
vec3 tongue(vec2 p, vec2 span, vec2 sweep, float thickness, float phase) {
	float distance_along = clamp((p.x - span.x) / (span.y - span.x), 0.0, 1.0);
	float wave = 8.5 * distance_along - 11.0 * trail_time + phase;
	float curl = sin(wave) + 0.30 * sin(1.8 * wave + phase);
	float center = sweep.x + distance_along * (sweep.y + 0.084 * curl);
	float width = thickness * sqrt(1.0 - distance_along) * (1.0 + 0.13 * sin(wave + 0.8));
	float edge = abs(p.y - center) / max(width, 0.001);
	float shape = smoothstep(span.x, span.x + 0.052, p.x);
	shape *= 1.0 - smoothstep(span.y - 0.095, span.y, p.x);
	float halo = 1.0 - smoothstep(0.82, 1.58, edge);
	float body = 1.0 - smoothstep(0.75, 1.04, edge);
	float core = (1.0 - smoothstep(0.14, 0.67, edge)) * (1.0 - 0.51 * distance_along);
	core *= 0.83 + 0.17 * sin(wave + 2.0 * edge);
	return vec3(halo, body, core) * shape;
}

float embers(vec2 p) {
	float brightness = 0.0;
	for (int i = 0; i < 9; i++) {
		float seed = float(i);
		float offset = fract(seed * 0.618034 + 0.29);
		float rate = 0.88 + 0.52 * offset;
		float age = fract(trail_time * rate + offset);
		float side = 2.0 * step(0.5, offset) - 1.0;
		float x = 0.20 + 0.76 * age;
		float y = side * (0.06 + age * (0.15 + 0.17 * offset));
		y += sin(9.0 * age + 6.0 * offset) * 0.067;
		vec2 spark = (p - vec2(x, y)) / vec2(0.015 + 0.009 * surge, 0.026);
		float envelope = smoothstep(0.0, 0.13, age) * (1.0 - smoothstep(0.59, 1.0, age));
		float glow = (1.0 - smoothstep(0.20, 1.0, length(spark))) * envelope;
		brightness = max(brightness, glow);
	}
	return brightness;
}

void fragment() {
	vec2 p = UV - vec2(0.0, 0.5);
	p.y /= 1.0 + 0.11 * surge;
	vec3 fire = tongue(p, vec2(0.00, 1.00), vec2(0.015, -0.015), 0.203, 0.0);
	fire = max(fire, tongue(p, vec2(0.04, 0.83), vec2(-0.06, -0.235), 0.142, 1.8));
	fire = max(fire, tongue(p, vec2(0.04, 0.74), vec2(0.065, 0.218), 0.135, 3.9));
	fire = max(fire, tongue(p, vec2(0.14, 0.95), vec2(-0.10, 0.140), 0.113, 5.6));
	fire = max(fire, tongue(p, vec2(0.10, 0.63), vec2(0.12, 0.120), 0.120, 2.8));

	float spark = embers(p) * (0.54 + 0.24 * energy + 0.22 * surge);
	float alpha = max(0.38 * fire.x, fire.y);
	alpha = max(alpha, spark) * (0.76 + 0.24 * max(energy, surge));
	float cooling = 0.37 * smoothstep(0.28, 1.0, p.x);
	vec3 plume = mix(flame_color.rgb, flame_edge_color.rgb, cooling);
	vec3 color = mix(flame_edge_color.rgb, plume, fire.y);
	float heat = smoothstep(0.03, 0.88, max(fire.z, spark));
	color = mix(color, flame_core_color.rgb, heat);
	COLOR = vec4(color * alpha, alpha);
}
