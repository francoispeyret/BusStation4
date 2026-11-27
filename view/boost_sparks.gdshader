shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;

uniform float spark_clock = 0.0;
uniform float nozzle_spacing = 0.85;
uniform vec4 ember : source_color = vec4(1.0, 0.37, 0.13, 1.0);
uniform vec4 amber : source_color = vec4(1.0, 0.65, 0.045, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.86, 0.16, 1.0);
uniform vec4 ivory : source_color = vec4(1.0, 0.985, 0.78, 1.0);
varying float brightness;
varying vec3 spark_color;

vec3 random_flight(float id, float cycle) {
	vec3 p = fract(vec3(id, cycle, id + cycle) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

void vertex() {
	float id = float(INSTANCE_ID) + 0.5;
	float side = (INSTANCE_ID % 2 == 0) ? -1.0 : 1.0;
	float flight = mix(0.24, 0.48, fract(id * 0.618034));
	float persistence = mix(0.055, 0.14, fract(id * 0.414214));
	float period = flight + persistence;
	float cycle = spark_clock / period + fract(id * 0.754878);
	float age = fract(cycle) * period;
	vec3 launch = random_flight(id, floor(cycle));
	vec3 shape = random_flight(id + 41.7, floor(cycle));

	// Chaque rangée du ruban rejoint une position réellement parcourue.
	// Après l'extinction de la tête, la queue la rattrape et se dissipe.
	float t = mix(max(0.0, age - persistence), min(age, flight), UV.y);
	float freshness = clamp(1.0 - (age - t) / persistence, 0.0, 1.0);
	float birth = spark_clock - age;
	float gust = sin(13.0 * birth + side * 1.9 + 1.6 * sin(5.3 * birth + side));
	vec2 kick = vec2(side * (mix(-3.4, 16.8, launch.x) + 2.8 * gust), mix(2.0, 9.0, launch.z));
	vec2 wake = vec2(side * mix(-5.5, 5.0, shape.z), mix(11.0, 16.0, shape.y));
	float drag = 1.0 / (1.0 + mix(4.0, 8.0, shape.x) * t);
	// L'air rabat vers l'arrière les étincelles éjectées latéralement.
	vec2 offset = t * (wake + (kick - wake) * drag);
	vec2 tangent = wake + (kick - wake) * drag * drag;
	float lift = mix(2.6, 9.2, launch.y);
	float gravity = mix(21.0, 33.0, shape.z);
	vec3 center = vec3(side * nozzle_spacing + (shape.x - 0.5) * 0.19 + offset.x,
		(shape.y - 0.5) * 0.12 + t * (lift - 0.5 * gravity * t), offset.y);
	vec3 velocity = vec3(tangent.x, lift - gravity * t, tangent.y);

	vec3 direction = normalize((MODELVIEW_MATRIX * vec4(velocity, 0.0)).xyz);
	vec2 across = vec2(-direction.y, direction.x) / max(length(direction.xy), 0.001);
	float width = mix(0.028, 0.059, shape.x) * mix(0.20, 1.0, freshness);
	VERTEX = (MODELVIEW_MATRIX * vec4(center, 1.0)).xyz;
	VERTEX.xy += across * (UV.x - 0.5) * width;
	float cooling = smoothstep(0.55, 1.0, t / flight);
	vec3 hot = mix(gold.rgb, ivory.rgb, smoothstep(0.16, 0.86, launch.z));
	vec3 cold = mix(amber.rgb, ember.rgb, smoothstep(0.38, 0.91, launch.x));
	spark_color = mix(cold, hot, freshness * freshness * (1.0 - 0.55 * cooling));
	brightness = smoothstep(0.0, 0.94, freshness) * (1.0 - 0.4 * cooling);
}

void fragment() {
	float edge = 1.0 - smoothstep(0.25, 0.5, abs(UV.x - 0.5));
	ALBEDO = spark_color;
	ALPHA = brightness * edge;
}
