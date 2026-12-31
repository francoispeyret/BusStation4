shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform bool exhaust = false;
uniform float opacity = 1.0;
uniform vec4 tint : source_color = vec4(0.0);
uniform float size_scale = 1.0;
// (temps depuis la première émission, durée de vie). À zéro, les autres
// effets qui partagent ce matériau fournissent directement la pose et l’âge.
uniform vec2 puff_clock = vec2(0.0);

varying float age;
varying float seed;
varying float puff_opacity;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_2d(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

void vertex() {
	age = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	puff_opacity = INSTANCE_CUSTOM.a;
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	float spread = INSTANCE_CUSTOM.b;
	if (puff_clock.y > 0.0) {
		float seconds = max(0.0, puff_clock.x - INSTANCE_CUSTOM.a);
		age = seconds / puff_clock.y;
		seed = COLOR.r;
		puff_opacity = 1.0;
		spread = 0.0;
		// Inertie du véhicule, freinage par l’air, ascension et dérive latérale.
		vec3 drift = INSTANCE_CUSTOM.xyz * ((1.0 - exp(-3.0 * seconds)) / 3.0);
		drift.y += seconds * (2.3 + 0.8 * seed);
		drift.x += seconds * (0.4 + 0.32 * sin(seconds * 3.0 + TAU * seed));
		center += mat3(MODELVIEW_MATRIX) * drift;
	}
	float size = mix(exhaust ? 0.51 : 0.48, exhaust ? 1.80 : 2.6, age) * mix(0.82, 1.18, seed);
	size *= size_scale * mix(1.0, 1.9, spread);
	// Le centre reste dans le monde ; seule la silhouette se tourne vers la caméra.
	VERTEX = center + vec3(VERTEX.xy * size, 0.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 swirl = p * 2.2 + vec2(17.0 * seed + age * 0.4, 11.0 * seed - age * 0.7);
	float cloud = 0.68 * noise_2d(swirl) + 0.32 * noise_2d(swirl * 2.4);
	float edge = length(p) + 0.54 * (cloud - 0.5);
	float density = 1.0 - smoothstep(0.45, 0.90, edge);
	float light = clamp(0.78 * cloud - 0.2 * p.y + 0.16 * age, 0.0, 1.0);
	ALBEDO = mix(vec3(0.045, 0.042, 0.041), vec3(0.26, 0.25, 0.24), light);
	ALBEDO = mix(ALBEDO, tint.rgb * mix(0.38, 1.30, light), tint.a);
	ALPHA = density * (exhaust ? 0.67 : 0.85) * opacity * puff_opacity * (1.0 - smoothstep(0.36, 1.0, age));
}
