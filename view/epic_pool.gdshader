shader_type spatial;
render_mode cull_disabled;

global uniform float scenery_wind_time;
varying vec2 point;

void vertex() {
	point = VERTEX.xz;
}

void fragment() {
	// Les flaques de la baleine gardent le contour et les reflets de l'eau de route.
	float d = length(point + 0.045 * sin(point.yx * 8.0));
	float crest = smoothstep(0.82, 1.0, sin(16.0 * d - scenery_wind_time * 4.4));
	float froth = smoothstep(0.90, 1.24, d);
	vec3 water = mix(vec3(0.015, 0.30, 0.70), vec3(0.16, 0.92, 1.0), 0.48 * crest + 0.5 * froth);
	ALBEDO = water;
	EMISSION = water * 0.38 + vec3(froth * crest * 0.44);
	ROUGHNESS = 0.22;
	SPECULAR = 0.65;
}
