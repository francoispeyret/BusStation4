shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

// La lumière de la cabine reste lisible quelle que soit l’heure sur la route.
uniform bool locked = false;
uniform float highlight = 0.0;
varying vec2 surface;

void vertex() {
	surface = VERTEX.xy;
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	float bevel = 1.0 - clamp(n.z, 0.0, 1.0);
	float light = dot(n.xy, vec2(0.28, 0.66));
	float reflection = pow(max(dot(n, normalize(vec3(0.22, 0.53, 0.82))), 0.0), 15.0);
	float grain = fract(52.982 * fract(dot(floor(surface * 120.0), vec2(0.06711, 0.00584)))) - 0.5;
	vec3 paint = COLOR.rgb;
	paint *= max(0.3, 0.99 + light - bevel * 0.25 + 0.054 * grain);
	paint += vec3(1.0, 0.78, 0.53) * reflection * (0.008 + 0.44 * bevel);
	paint += highlight * (paint * 0.19 + vec3(0.07, 0.047, 0.02));
	if (locked) {
		paint = vec3(dot(paint, vec3(0.26, 0.61, 0.13))) * vec3(0.65, 0.54, 0.7);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(paint, vec3(1.0 / 2.2)) : paint;
}
