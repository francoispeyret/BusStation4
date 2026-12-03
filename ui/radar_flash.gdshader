shader_type canvas_item;
render_mode unshaded;

uniform vec2 origin = vec2(0.5);
uniform float aspect = 1.0;
uniform float age = 0.0;

void fragment() {
	vec2 proportions = vec2(aspect, 1.0);
	vec2 offset = (UV - origin) * proportions;
	float distance_from_radar = length(offset);
	float farthest_corner = length(max(origin, 1.0 - origin) * proportions);
	float expansion = pow(clamp(age / 0.075, 0.0, 1.0), 0.78);
	float radius = mix(0.05, farthest_corner * 1.32, expansion);
	float light = 1.0 - smoothstep(radius * 0.77, radius, distance_from_radar);

	vec2 rays = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96)) * offset;
	float streak = exp(-abs(rays.y) * 145.0 - abs(rays.x) * 12.0)
		+ 0.75 * exp(-abs(rays.x) * 160.0 - abs(rays.y) * 24.0);
	float intensity = 1.0 - smoothstep(0.078, 0.24, age);
	float sparkle = 1.0 - smoothstep(0.025, 0.092, age);
	float opacity = clamp(0.91 * light + 0.58 * streak * sparkle, 0.0, 1.0);

	COLOR = vec4(vec3(1.0, 0.987, 0.955), intensity * opacity);
}
