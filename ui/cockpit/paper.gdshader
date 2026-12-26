shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

varying vec2 page;

void vertex() {
	page = VERTEX.xy;
}

void fragment() {
	// Le papier reste lisible indépendamment de l’exposition du garage.
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float diffuse = max(0.0, dot(n, normalize(vec3(-.25, .48, 1.0))));
	float fold = 1.0 - smoothstep(0.0, .17, abs(page.x));
	float grain = fract(52.982 * fract(dot(floor(page * 120.), vec2(.06711, .00584)))) - .5;
	vec3 tint = COLOR.rgb * (.48 + .58 * diffuse + .07 * grain - .09 * fold);
	ALBEDO = OUTPUT_IS_SRGB ? pow(tint, vec3(1.0 / 2.2)) : tint;
}
