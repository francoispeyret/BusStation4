shader_type spatial;

global uniform vec4 landscape_haze;
global uniform vec2 landscape_haze_distances;

varying vec3 metal_position;

float hash(vec3 p) {
	vec3 n = fract(p * vec3(0.1031, 0.11369, 0.13787));
	n += dot(n, n.yzx + 19.19);
	return fract((n.x + n.y) * n.z);
}

float noise_3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec2 lower = vec2(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
		mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x));
	vec2 upper = vec2(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
		mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x));
	return mix(mix(lower.x, lower.y, f.y), mix(upper.x, upper.y, f.y), f.z);
}

void vertex() {
	metal_position = VERTEX;
}

void fragment() {
	vec3 p = metal_position * vec3(2.7, 3.4, 9.2);
	float grain = noise_3d(p * 9.0);
	float corrosion = smoothstep(0.60, 0.79, noise_3d(p) * 0.77 + grain * 0.23);
	vec3 rust = mix(vec3(0.19, 0.062, 0.028), vec3(0.48, 0.20, 0.075), grain);
	vec3 paint = mix(COLOR.rgb * (0.85 + 0.30 * grain), rust, corrosion * 0.70);
	if (!OUTPUT_IS_SRGB) {
		paint = mix(paint / 12.92, pow((paint + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), paint));
	}
	ALBEDO = paint;
	METALLIC = mix(0.28, 0.03, corrosion);
	ROUGHNESS = mix(0.42, 0.86, corrosion);
	float beyond = max(0.0, length(VERTEX) - landscape_haze_distances.x);
	float haze = landscape_haze.a * (1.0 - exp(-beyond / landscape_haze_distances.y));
	FOG = vec4(landscape_haze.rgb, haze);
}
