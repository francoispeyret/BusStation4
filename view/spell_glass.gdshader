shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float elapsed : hint_range(0.0, 1.0) = 0.0;

varying float local_height;

void vertex() {
	local_height = VERTEX.y * 0.5 + 0.5;
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	vec3 eye = normalize(VIEW);
	float fresnel = pow(1.0 - clamp(dot(normal, eye), 0.0, 1.0), 2.4);
	vec3 reflected = (INV_VIEW_MATRIX * vec4(reflect(-eye, normal), 0.0)).xyz;
	float sky = exp(-pow((reflected.y - 0.45) * 5.0, 2.0));
	float sun_glint = pow(max(dot(reflected, normalize(vec3(-0.54, 0.70, 0.58))), 0.0), 30.0);
	vec2 window = (normal.xy - vec2(-0.38, 0.48)) * vec2(5.4, 7.6);
	float glint = min(1.0, sun_glint + 0.92 * exp(-dot(window, window)));
	float angle = fract(atan(normal.x, normal.y + 0.00001) / TAU + 1.0);
	float grey = elapsed <= 0.0 ? 0.0 : 1.0 - smoothstep(elapsed - 0.012, elapsed + 0.012, angle);
	grey = max(grey, step(1.0, elapsed));
	vec3 glass = mix(vec3(0.23, 0.52, 0.73), vec3(0.84, 0.96, 1.0),
		clamp(fresnel * 0.55 + sky * 0.31 + glint, 0.0, 1.0));
	float glass_alpha = min(0.88, 0.10 + fresnel * 0.48 + sky * 0.13 + glint * 0.60);
	if (fill < 1.0) {
		float liquid = 1.0 - smoothstep(fill - 0.025, fill + 0.025, local_height);
		float line = 1.0 - smoothstep(0.0, 0.045, abs(local_height - fill));
		glass = mix(glass, vec3(0.35, 0.79, 0.98), liquid * 0.60 + line * 0.35);
		glass_alpha = min(0.91, glass_alpha * mix(0.38, 1.0, liquid) + 0.22 * liquid + 0.46 * line);
	}
	ALBEDO = mix(glass, vec3(0.40 + 0.24 * fresnel + 0.13 * glint), grey);
	ALPHA = mix(glass_alpha, 0.82, grey);
}
