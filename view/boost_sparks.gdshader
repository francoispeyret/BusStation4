shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform float spark_clock = 0.0;
uniform float nozzle_spacing = 0.85;
uniform vec4 gold : source_color = vec4(1.0, 0.76, 0.065, 1.0);
uniform vec4 lemon : source_color = vec4(1.0, 0.985, 0.59, 1.0);
varying float brightness;
varying float heat;

vec3 random_flight(float id, float cycle) {
	vec3 p = fract(vec3(id, cycle, id + cycle) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

void vertex() {
	float id = float(INSTANCE_ID) + 0.5;
	float side = (INSTANCE_ID % 2 == 0) ? -1.0 : 1.0;
	float lifetime = mix(0.19, 0.42, fract(id * 0.618034));
	float cycle = spark_clock / lifetime + fract(id * 0.754878);
	float phase = fract(cycle);
	float age = phase * lifetime;
	vec3 launch = random_flight(id, floor(cycle));
	vec3 shape = random_flight(id + 41.7, floor(cycle));
	// Chaque sortie pulse à son propre rythme, fixé à la naissance du trait.
	float birth = spark_clock - age;
	float pulse = 0.5 + 0.5 * sin(23.0 * birth + side * 2.1 + 1.8 * sin(8.1 * birth + side));
	vec3 velocity = vec3(side * (mix(-0.9, 3.5, launch.x) + 0.55 * pulse),
		mix(0.6, 4.4, launch.y) + 0.65 * pulse, mix(8.5, 17.0, launch.z));
	vec3 center = vec3(side * nozzle_spacing + (shape.x - 0.5) * 0.15, (shape.y - 0.5) * 0.10, 0.0);
	center += velocity * age;
	center.y -= 5.5 * age * age;
	velocity.y -= 11.0 * age;

	// Le trait reste face à la caméra et s'allonge dans le sens du mouvement.
	vec3 direction = normalize((MODELVIEW_MATRIX * vec4(velocity, 0.0)).xyz);
	vec2 across = vec2(-direction.y, direction.x) / max(length(direction.xy), 0.001);
	float streak = mix(0.09, 0.46, shape.z * shape.z) * (0.8 + 0.45 * pulse);
	float width = mix(0.024, 0.054, shape.x) * mix(0.18, 1.0, UV.y);
	VERTEX = (MODELVIEW_MATRIX * vec4(center, 1.0)).xyz + direction * ((UV.y - 1.0) * streak);
	VERTEX.xy += across * (UV.x - 0.5) * width;
	brightness = (0.72 + 0.28 * pulse) * (1.0 - smoothstep(0.64, 1.0, phase));
	heat = (1.0 - 0.5 * phase) * mix(0.45, 1.0, shape.y);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.25, 0.5, abs(UV.x - 0.5));
	ALBEDO = mix(gold.rgb, lemon.rgb, heat * UV.y);
	ALPHA = brightness * edge * smoothstep(0.0, 0.36, UV.y);
}
