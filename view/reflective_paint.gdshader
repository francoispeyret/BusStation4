shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://view/coach_shadow.gdshaderinc"
#include "res://view/oil_brush.gdshaderinc"

uniform float night : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Les couleurs des maillages BS3 sont stockées en sRGB.
	vec3 paint = COLOR.rgb;
	if (abs(COLOR.a - 0.72) < 0.04) {
		paint = clamp(painted_oil(paint, UV2), 0.0, 1.0);
	}
	if (!OUTPUT_IS_SRGB) {
		paint = mix(pow((paint + 0.055) / 1.055, vec3(2.4)), paint / 12.92, lessThanEqual(paint, vec3(0.04045)));
	}
	paint *= 1.0 - coach_shade(world_position, SCREEN_UV);
	float glow = 0.5 * night;
	ALBEDO = paint * (1.0 - glow);
	EMISSION = min(vec3(1.0), paint * vec3(1.16, 1.09, 1.03)) * glow;
	ROUGHNESS = 1.0;
}
