shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform float half_length;
uniform vec3 tube : source_color = vec3(0.0, 0.92, 1.0);
uniform float gain = 0.0;
uniform float charge = 0.0;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	// Le reflet épouse la caisse. Les feux rouges se reflètent derrière le diffuseur.
	vec2 q = abs(ground) - vec2(1.16, half_length - 0.55);
	float edge = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.44;
	float halo = 1.0 - smoothstep(0.0, 0.94, abs(edge));
	float strip = 1.0 - smoothstep(0.0, 0.19, abs(edge));
	float tail = length(vec2(abs(ground.x) - 0.85, 0.68 * (ground.y - half_length - 0.2)));
	vec3 wash = mix(tube, vec3(1.0, 0.21, 0.035), charge) * (0.70 * halo * halo + 0.29 * strip);
	wash += vec3(1.0, 0.045, 0.12) * (0.40 + 0.38 * charge) * (1.0 - smoothstep(0.0, 0.84, tail));
	ALBEDO = reflected_energy(wash);
	ALPHA = gain;
}
