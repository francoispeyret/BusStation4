shader_type spatial;
render_mode unshaded, fog_disabled;

varying vec2 pane;

void vertex() {
	pane = VERTEX.xy;
}

void fragment() {
	float y = clamp((pane.y - 5.2) * .48, 0., 1.);
	vec3 sky = mix(vec3(.57, .41, .83), vec3(.12,.32, .94), y);
	// Les nappes violettes et les arêtes claires se poursuivent d’une vitre à l’autre.
	float h = abs(fract(pane.x * .21 + .25) - .5) * 1.1 + .26;
	float bank = step(y + .15 * sin(pane.x * .89), h);
	sky = mix(sky, vec3(.93, .64, .77), bank * .74);
	sky = mix(sky, vec3(.26, .27, .61), step(y, h * .55));
	sky *= .84 + .16 * step(.37, fract(.16 * pane.x - .3 * y));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(sky) : sky;
}
