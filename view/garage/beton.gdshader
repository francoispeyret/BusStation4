shader_type spatial;

uniform float turn;
varying vec2 floor_pos;

void vertex() {
	floor_pos = VERTEX.xz;
}

float grain(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

void fragment() {
	vec2 p = floor_pos;
	float grit = grain(floor(p * 115.0));
	float wear = grain(floor(p * vec2(5.0, 78.0)));
	vec2 joint = abs(mod(p + vec2(1.25, 0.1), 3.5) - 1.75);
	vec3 base = vec3(0.086, 0.101, 0.14);
	// Ancien marquage au sol, effacé par le passage des roues.
	float edge = abs(abs(p.x) - 2.45);
	if (p.y > -5.0 && (edge < 0.053 || (edge < 0.24 && edge > 0.18)) && grit + wear * 0.65 > 0.46) {
		base = vec3(0.53, 0.29, 0.05);
	}
	base *= 0.76 + 0.36 * grit + 0.12 * wear;
	base *= 0.5 + 0.5 * smoothstep(0.003, 0.018, min(joint.x, joint.y));
	// Ombre de contact de la semelle, dans son repère local.
	vec2 local = abs(mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p);
	float contact = smoothstep(1.11, 1.35, max(local.x, local.y));
	ALBEDO = base * mix(0.16, 1.0, contact);
	ROUGHNESS = 0.63 + 0.25 * grit;
}
