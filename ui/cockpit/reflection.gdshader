shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D portraits : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 crop;

void fragment() {
	vec2 p = UV - 0.5;
	vec3 face = texture(portraits, crop.xy + vec2(-p.x, p.y) * crop.zw).rgb;
	// Légère ombre du boîtier et deux reflets de vitres de part et d’autre du regard.
	float shade = smoothstep(0.10, 0.42, dot(p, p));
	float u = UV.x + p.y * 0.19;
	float sky = (1.0 - smoothstep(0.13, 0.14, u)) * (1.0 - UV.y);
	sky += smoothstep(0.81, 0.82, u) * (1.0 - smoothstep(0.88, 0.89, u));
	sky += 0.6 * smoothstep(0.91, 0.915, u) * (1.0 - smoothstep(0.93, 0.935, u));
	vec3 glass = face * vec3(0.96, 0.99, 1.0);
	glass = mix(glass, vec3(0.52, 0.83, 1.0), sky * (OUTPUT_IS_SRGB ? 0.18 : 0.095));
	ALBEDO = glass * (1.0 - shade * (OUTPUT_IS_SRGB ? 0.29 : 0.52));
}
