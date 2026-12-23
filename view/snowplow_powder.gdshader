shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

varying flat float age;
varying flat float seed;
varying flat float opacity;

void vertex() {
	age = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	opacity = INSTANCE_CUSTOM.a;
	float diameter = INSTANCE_CUSTOM.b * mix(0.88, 1.12, seed);
	VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy * diameter, 0.0);
}

// Volutes cotonneuses : les lobes gonflent en roulant et se fondent les uns dans les autres.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float phase = seed * 6.28318 + age * (seed - 0.5) * 4.0;
	vec2 axis = vec2(cos(phase), sin(phase));
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float shell = length(q) - 0.64;
	float lobe = min(length(q - vec2(0.34, 0.11)) - 0.45, length(q + vec2(0.28, 0.29)) - 0.42);
	lobe = min(lobe, length(q - vec2(-0.19, 0.39)) - 0.36);
	float edge = min(shell, lobe) - 0.055 * pow(max(1.0 - abs(lobe - shell) * 4.0, 0.0), 2.0);
	float light = clamp(0.59 - 0.53 * p.y - 0.26 * p.x - 0.47 * edge + 0.12 * seed, 0.0, 1.0);
	vec3 snow = mix(vec3(0.33, 0.50, 0.78), vec3(1.0, 0.993, 0.955), light);
	ALBEDO = OUTPUT_IS_SRGB ? snow : snow * snow;
	float density = 1.0 - smoothstep(-0.17, 0.14, edge);
	ALPHA = density * opacity * smoothstep(0.0, 0.085, age) * (1.0 - smoothstep(0.68, 1.0, age));
}
