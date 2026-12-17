shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, depth_draw_never;

// Même horloge que les suspensions. À l’arrêt, le faisceau reste dégagé.
uniform float seconds = 0.0;
varying float intensity;

void vertex() {
	float id = float(INSTANCE_ID);
	float phase = id * 2.40;
	float drift = seconds * (0.50 + 0.34 * fract(id * 0.41));
	VERTEX.x += 0.17 * sin(phase + drift) + 0.04 * cos(2.1 * drift);
	VERTEX.y += 0.24 * sin(phase * 2.3 + drift * 0.71);
	VERTEX.z += 0.09 * cos(phase + drift);
	float glint = smoothstep(-0.5, 1.0, sin(phase + 1.45 * drift));
	intensity = smoothstep(0.0, 1.35, seconds) * glint * 0.45;
}

void fragment() {
	ALBEDO = vec3(1.0, 0.63, 0.28);
	ALPHA = intensity * (1.0 - smoothstep(0.0, 0.50, length(UV - vec2(0.5))));
}
