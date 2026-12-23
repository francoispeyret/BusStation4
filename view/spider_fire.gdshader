shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

// Chaque lobe garde son relief en tournant. En refroidissant, les bords
// passent par le cuivre puis le charbon avant que la fumée ne prenne le relais.
varying vec3 local;
varying float life;
varying float seed;

void vertex() {
	life = INSTANCE_CUSTOM.r;
	seed = INSTANCE_CUSTOM.g;
	local = VERTEX * 2.0;
	VERTEX *= 1.0 + 0.105 * sin(dot(local, vec3(4.0, 6.0, 2.0)) + seed * 12.0 + life * 3.0);
}

void fragment() {
	vec3 p = local * 4.7 + vec3(seed * 11.0, -life * 4.0, seed * 5.0);
	float billow = dot(sin(p + sin(p.zxy * 1.63)), vec3(0.095));
	float facing = max(dot(normalize(NORMAL), normalize(VIEW)), 0.0);
	float fire = 1.18 - life + billow + 0.37 * facing - 0.18 * local.y;
	fire = floor(fire * 9.0) / 9.0;
	vec3 ash = mix(vec3(0.07, 0.052, 0.09), vec3(0.32, 0.088, 0.046), facing);
	vec3 ember = mix(ash, vec3(0.98, 0.18, 0.024), smoothstep(0.28, 0.65, fire));
	vec3 flame = mix(ember, vec3(1.0, 0.66, 0.062), smoothstep(0.72, 0.99, fire));
	vec3 hot = mix(flame, vec3(1.0, 0.98, 0.73), smoothstep(1.02, 1.34, fire));
	ALBEDO = OUTPUT_IS_SRGB ? hot : pow(hot, vec3(2.2));
}
