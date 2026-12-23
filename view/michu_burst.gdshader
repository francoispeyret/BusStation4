shader_type spatial;
render_mode unshaded, shadows_disabled;

// Des lobes décalés et des aplats de chaleur suivent l’âge simulé du souffle.
varying vec3 local;
varying vec2 state;

void vertex() {
	state = INSTANCE_CUSTOM.xy;
	local = VERTEX;
	vec3 cell = local * 9.0 + vec3(state.y * 8.0, state.x * 2.8, 0.0);
	VERTEX *= 1.0 + dot(sin(cell) * cos(cell.zxy * 1.65), vec3(0.092));
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = max(dot(n, VIEW), 0.0);
	vec3 cell = local * 11.0 + vec3(state.y * 8.0, state.x * 2.8, 0.0);
	float detail = dot(sin(cell) * cos(cell.zxy * 1.65), vec3(0.09));
	float heat = state.x + 0.31 * facing - n.y * 0.21 + detail;
	vec3 smoke = mix(vec3(0.036, 0.027, 0.058), vec3(0.14, 0.155, 0.23), 0.55 + 0.4 * n.y + detail);
	vec3 fire = mix(vec3(0.56, 0.042, 0.012), vec3(1.35, 0.19, 0.009), smoothstep(0.32, 0.39, heat));
	fire = mix(fire, vec3(1.6, 0.55, 0.032), smoothstep(0.58, 0.63, heat));
	fire = mix(fire, vec3(1.95, 1.46, 0.32), smoothstep(0.86, 0.92, heat));
	vec3 tint = mix(smoke, fire, smoothstep(0.18, 0.28, heat));
	ALBEDO = OUTPUT_IS_SRGB ? pow(tint, vec3(1.0 / 2.2)) : tint;
}
