shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform float hue_shift = 0.0;
uniform float opacity = 1.0;

uniform float beacon = 0.0;
uniform float boost = 0.0;
uniform float equalizer = 0.0;
varying float side;

void vertex() {
	side = sign(VERTEX.x);
	// UV.x est le pied de la barrette et UV.y son canal. Les autres néons restent fixes.
	if (equalizer > 0.0 && UV.y > 0.0) {
		float beat = 0.78 + 0.22 * sin(7.5 * equalizer + 1.4 * UV.y);
		VERTEX.y = UV.x + (VERTEX.y - UV.x) * beat;
	}
}

void fragment() {
	vec3 color = COLOR.rgb;
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float chroma = high - low;
	if (hue_shift > 0.0 && chroma > 0.001) {
		float hue;
		if (high == color.r) {
			hue = (color.g - color.b) / chroma;
		} else if (high == color.g) {
			hue = 2.0 + (color.b - color.r) / chroma;
		} else {
			hue = 4.0 + (color.r - color.g) / chroma;
		}
		vec3 offsets = vec3(0.0, 2.0 / 3.0, 1.0 / 3.0);
		vec3 rainbow = clamp(abs(fract(hue / 6.0 + hue_shift + offsets) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
		color = low + chroma * rainbow;
	}
	ALBEDO = pigment_rgb(color) * (1.0 + boost + 0.85 * beacon * side);
	ALPHA = opacity;
	ALPHA_HASH_SCALE = 1.0;
}
