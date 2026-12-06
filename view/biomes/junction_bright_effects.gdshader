shader_type spatial;
render_mode world_vertex_coords, unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled;

uniform bool sparkles = false;
global uniform float scenery_wind_time;
varying float pulse;

void vertex() {
	if (sparkles) {
		float phase = INSTANCE_CUSTOM.x * 6.283185;
		float time = scenery_wind_time * (1.05 + 0.52 * INSTANCE_CUSTOM.y);
		pulse = pow(0.5 + 0.5 * sin(time + phase), 3.5);
		vec3 anchor = MODEL_MATRIX[3].xyz;
		anchor.y += sin(0.72 * time + phase) * INSTANCE_CUSTOM.z;
		float size = length(MODEL_MATRIX[0].xyz) * (0.63 + 0.37 * pulse);
		// Les éclats restent lisibles de face quand la caméra dépasse le château.
		VERTEX = anchor + size * ((UV.x - 0.5) * MAIN_CAM_INV_VIEW_MATRIX[0].xyz
			+ (0.5 - UV.y) * MAIN_CAM_INV_VIEW_MATRIX[1].xyz);
	}
	vec2 forward = normalize(-MAIN_CAM_INV_VIEW_MATRIX[2].xz);
	float depth = max(0.0, dot(VERTEX.xz - MAIN_CAM_INV_VIEW_MATRIX[3].xz, forward) - 24.0);
	VERTEX.y -= 0.00095 * depth * depth;
}

void fragment() {
	if (sparkles) {
		vec2 uv = abs(2.0 * UV - 1.0);
		float arms = min(3.2 * sqrt(uv.x) + 0.72 * uv.y, 3.2 * sqrt(uv.y) + 0.72 * uv.x);
		float cross_shape = 1.0 - smoothstep(0.42, 0.81, arms);
		float halo = max(0.0, 1.0 - length(uv)) * 0.22;
		ALBEDO = mix(vec3(0.60, 0.91, 1.0), vec3(1.0, 1.0, 0.94), cross_shape);
		ALPHA = (cross_shape + halo) * (0.12 + 0.88 * pulse);
	} else {
		float band = UV.x * 4.72;
		vec3 hue = clamp(abs(mod(band + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
		// Le rouge est à l'extérieur du ruban, le violet au bord intérieur.
		ALBEDO = mix(hue, vec3(1.0, 0.96, 0.93), 0.37);
		float rim = smoothstep(0.0, 0.13, UV.x) * (1.0 - smoothstep(0.87, 1.0, UV.x));
		float ends = smoothstep(0.01, 0.16, UV.y) * (1.0 - smoothstep(0.84, 0.99, UV.y));
		ALPHA = 0.84 * rim * ends;
	}
}
