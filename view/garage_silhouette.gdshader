shader_type spatial;
render_mode unshaded, blend_mix, cull_back, shadows_disabled, fog_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	ALBEDO = mix(vec3(0.008, 0.010, 0.013), vec3(0.040, 0.049, 0.058), edge);
	ALPHA = opacity * mix(0.78, 0.86, edge);
}
