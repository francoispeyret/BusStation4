shader_type spatial;
render_mode cull_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform float night = 0.0;
uniform float charge = 0.0;
uniform float linked = 0.0;
uniform float phase = 0.0;
uniform vec3 tube : source_color = vec3(0.0, 0.92, 1.0);
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	// Le convertisseur attribue un canal par optique et conserve l'énergie du GLB.
	int channel = int(UV.x + 0.5);
	vec3 paint = pigment_rgb(COLOR.rgb);
	float energy = UV.y;
	float fill = mix(0.24, 0.11, night);
	ROUGHNESS = UV2.y;
	METALLIC = UV2.x;
	SPECULAR = 0.28;
	if (channel == 1) {
		energy *= 0.54 + 0.87 * night;
	} else if (channel == 2) {
		energy *= 0.52 + 0.48 * night + 0.85 * charge;
	} else if (channel == 3) {
		paint = mix(tube, vec3(1.0, 0.21, 0.035), charge);
		energy *= 0.55 + 0.36 * night + 0.32 * linked;
	} else if (channel == 4) {
		// Les colonnes de l'égaliseur montent et descendent au rythme de la course.
		float beat = 0.5 + 0.5 * sin(TAU * phase * 3.0 + local_point.x * 17.0);
		float level = 1.0 - smoothstep(0.69, 0.79, local_point.y - 0.30 * beat);
		energy *= 0.24 + 1.45 * max(charge, level);
	} else if (channel == 5) {
		float glint = pow(max(dot(NORMAL, normalize(vec3(0.3, 0.48, 0.83))), 0.0), 24.0);
		energy += 0.37 + 0.48 * night + charge + 1.35 * glint;
	}
	ALBEDO = paint;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 reflection = mix(vec3(0.035, 0.065, 0.11), tube * 0.42, linked);
	EMISSION = paint * (fill + energy) + reflection * rim;
}
