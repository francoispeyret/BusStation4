shader_type spatial;
render_mode cull_disabled;

#include "res://view/paint_light.gdshaderinc"

global uniform float fixture_light;
varying vec2 surface_position;

void vertex() {
	surface_position = VERTEX.xz;
}

void fragment() {
	// Les variations d'épaisseur dessinent des méandres fixes sur la chaussée.
	vec2 p = surface_position;
	p += 0.16 * sin(4.5 * p.yx + vec2(0.9, -0.5));
	p += 0.05 * cos(10.0 * p.yx - 3.0 * p);
	float thickness = 0.7 * p.x + 1.18 * dot(p, p) + 0.22 * sin(5.1 * p.y + 2.4 * p.x);
	thickness += 0.025 * sin(16.0 * p.y - 6.0 * p.x);

	// L'angle de vue fait changer la couleur du film à l'approche du bus.
	float phase = 1.85 * thickness + 0.52 * p.y + 0.18 + 0.63 * abs(dot(NORMAL, VIEW));
	vec3 spectrum = 0.65 + 0.35 * cos(TAU * phase + vec3(0.0, -2.35, 1.8));
	float band = 0.5 + 0.5 * cos(TAU * (thickness + 0.06));
	float strength = 0.14 + 0.65 * smoothstep(0.38, 1.0, band);

	// Atténuer les filets puis moyenner les couleurs à mesure que la flaque s'éloigne.
	float width = fwidth(phase);
	float fringe = smoothstep(0.75, 1.0, cos(TAU * (thickness * 3.0 + 0.25)));
	vec3 sheen = spectrum * strength + 0.18 * fringe * (1.0 - smoothstep(0.08, 0.32, width));
	sheen = mix(sheen, vec3(0.24, 0.26, 0.32), smoothstep(0.32, 0.95, width));
	sheen *= 1.0 - smoothstep(0.79, 0.98, UV.x);
	float rim = 1.0 - smoothstep(0.0, 0.045, abs(UV.x - 0.955));
	sheen += vec3(0.15, 0.21, 0.28) * rim * band;

	ALBEDO = pigment_rgb(COLOR.rgb) + pigment_rgb(sheen) * 0.46;
	EMISSION = pigment_rgb(sheen * mix(0.78, 0.57, fixture_light));
	ROUGHNESS = 0.29;
	SPECULAR = 0.55;
}
