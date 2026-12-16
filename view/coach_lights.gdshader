shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform float hue_shift = 0.0;
uniform float opacity = 1.0;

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
	ALBEDO = pigment_rgb(color);
	ALPHA = opacity;
	ALPHA_HASH_SCALE = 1.0;
}
