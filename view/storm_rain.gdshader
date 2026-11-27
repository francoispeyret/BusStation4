shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float rain_clock = 0.0;
uniform float opacity = 0.0;
uniform vec4 drop_color : source_color = vec4(0.72, 0.82, 0.90, 1.0);
varying float drop_alpha;

void vertex() {
	float age = INSTANCE_CUSTOM.r + rain_clock * mix(0.38, 0.57, INSTANCE_CUSTOM.g);
	float fall = fract(age);
	float length_m = mix(0.40, 0.76, INSTANCE_CUSTOM.b);
	float along = VERTEX.y * length_m;
	float lane = fract(INSTANCE_CUSTOM.a + floor(age) * 0.618034);
	VERTEX.x = VERTEX.x * mix(0.045, 0.085, INSTANCE_CUSTOM.a)
		+ (lane - 0.5) * 9.0 + (fall - 0.5) * 6.5 - along * (6.5 / 36.0);
	VERTEX.y = 14.0 - fall * 36.0 + along;
	VERTEX.z += (fall - 0.5) * 3.0 - along * (3.0 / 36.0);
	drop_alpha = mix(0.6, 1.0, INSTANCE_CUSTOM.b) * smoothstep(0.0, 0.04, fall)
		* (1.0 - smoothstep(0.96, 1.0, fall));
}

void fragment() {
	float edge = 1.0 - smoothstep(0.20, 0.51, abs(UV.x - 0.5));
	float trail = smoothstep(0.0, 0.65, UV.y) * (1.0 - smoothstep(0.84, 1.0, UV.y));
	ALBEDO = drop_color.rgb;
	ALPHA = opacity * drop_alpha * edge * trail;
}
