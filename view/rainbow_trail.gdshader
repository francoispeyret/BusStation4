shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

#include "res://view/paint_light.gdshaderinc"

uniform float opacity = 1.0;

// Six bandes dans les tons des pistes lumineuses du Néon Disco.
const vec3 COLORS[6] = {
	vec3(1.0, 0.20, 0.39), vec3(1.0, 0.52, 0.16), vec3(1.0, 0.92, 0.27),
	vec3(0.17, 0.96, 0.64), vec3(0.15, 0.72, 1.0), vec3(0.79, 0.35, 1.0)
};

void fragment() {
	float band = clamp(UV.x * 6.0 - 0.5, 0.0, 5.0);
	int index = int(band);
	vec3 color = mix(COLORS[index], COLORS[min(index + 1, 5)], smoothstep(0.35, 0.65, fract(band)));
	float edge = smoothstep(0.0, 0.045, min(UV.x, 1.0 - UV.x));
	ALBEDO = pigment_rgb(color) * (1.0 + 0.35 * (1.0 - UV.y));
	ALPHA = opacity * edge * (1.0 - smoothstep(0.0, 1.0, UV.y));
}
