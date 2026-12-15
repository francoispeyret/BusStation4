shader_type spatial;
render_mode cull_disabled;
#include "res://view/oil_brush.gdshaderinc"
#include "res://view/retroreflection.gdshaderinc"

uniform float emission_strength : hint_range(0.0, 1.0) = 0.0;

uniform bool reflective_stripes = false;
uniform bool pickup = false;
uniform bool ramp_marking = false;
uniform bool wet_surface = false;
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
	float glow = 0.5 * emission_strength;
	if (reflective_stripes) {
		// Seules les bandes claires des cônes et barrières renvoient le faisceau.
		float pale = smoothstep(0.47, 0.80, min(paint.r, min(paint.g, paint.b)));
		glow = pale * reflected_headlights(world_position);
	} else if (ramp_marking) {
		// Seule la surface peinte est balisée. L’or des chevrons domine les rives turquoise.
		float chevron = smoothstep(0.60, 0.83, paint.r);
		float shine = 0.53 + 0.12 * reflected_headlights(world_position);
		glow = max(glow, shine * mix(0.42, 1.0, chevron));
	} else if (pickup) {
		// Préserver le boîtier et faire ressortir la croix, l'éclair et leurs bordures.
		glow = 0.75 * emission_strength * smoothstep(0.55, 0.9, max(paint.r, max(paint.g, paint.b)));
	}
	if (!OUTPUT_IS_SRGB) {
		paint = mix(pow((paint + 0.055) / 1.055, vec3(2.4)), paint / 12.92, lessThanEqual(paint, vec3(0.04045)));
	}
	ALBEDO = paint * (1.0 - glow);
	EMISSION = min(vec3(1.0), paint * vec3(1.16, 1.09, 1.03)) * glow;
	SPECULAR = wet_surface ? 0.62 : 0.0;
	ROUGHNESS = wet_surface ? 0.27 : 1.0;
}
