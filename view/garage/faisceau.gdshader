shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 source;
uniform float slope;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// Nappes de brouillard froid à l'arrière du hangar.
float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float noise_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	// Intégrer la brume sur le seul segment visible entre la caméra et le décor.
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth * 2.0 - 1.0;
	#endif
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * (view.xyz / view.w);
	vec3 origin = INV_VIEW_MATRIX[3].xyz;
	vec3 dir = normalize(ray);
	float closest = dot(source * 0.5 - origin, dir);
	float start = max(0.0, closest - 4.8);
	float span = max(0.0, min(length(ray), closest + 4.8) - start);
	vec2 uv = (origin + dir * closest).xy * vec2(0.7, 2.5);
	float fog = noise_at(uv) * 0.46 + noise_at(uv * 2.3) * 0.26 + noise_at(uv * 4.9) * 0.15;
	float haze = exp(-abs(dir.y + 0.24) * 7.0) * smoothstep(9.8, 16.0, length(ray));
	float glow = 0.0;
	for (int i = 0; i < 16; i++) {
		vec3 p = origin + dir * (start + (float(i) + 0.5) * span / 16.0);
		float h = clamp(p.y / source.y, 0.0, 1.0);
		float r = length(p.xz - source.xz * h) / max(0.01, slope * (source.y - p.y));
		glow += (1.0 - smoothstep(0.54, 1.03, r)) * (0.003 + 0.19 * h * h);
	}
	ALBEDO = vec3(1.0, 0.91, 0.75) * glow * span / 16.0 * (0.83 + fog * 0.42);
	ALBEDO += vec3(0.037, 0.05, 0.078) * fog * haze;
	// Le moteur de compatibilité additionne directement les intensités en sRGB.
	if (OUTPUT_IS_SRGB) {
		ALBEDO = 6.0 * ALBEDO / (1.0 + 14.0 * ALBEDO);
	}
	ALPHA = 1.0;
}
