shader_type spatial;
render_mode unshaded, shadows_disabled;

// Le latex s'amincit près du nœud.
void vertex() {
	VERTEX.xz *= 1.0 + 0.32 * VERTEX.y;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float rim = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 2.0);
	float light = smoothstep(-0.88, 0.68, dot(n, normalize(vec3(-0.36, 0.84, 0.40))));
	vec2 glint = (n.xy - vec2(-0.37, 0.54)) * vec2(5.4, 8.0);
	float shine = 1.0 - smoothstep(0.35, 1.20, dot(glint, glint));
	vec3 tint = COLOR.rgb * mix(0.49, 1.08, light);
	ALBEDO = mix(tint, vec3(1.0), 0.35 * rim + 0.80 * shine);
}
