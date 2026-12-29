shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://view/sea_caustics.gdshaderinc"

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic;
uniform bool dark;
uniform bool submerged;
uniform float clock;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	vec3 skin = texture(coat, UV).rgb;
	vec3 normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float light = sea_caustics(world.xz * 0.74 + world.y * 0.4, clock * 1.4);
	float glow = max(normal.y, 0.0) * (0.03 + 0.24 * light);
	float rise = smoothstep(-146.0, -18.0, world.y);
	vec3 tint = dark ? vec3(0.09, 0.16, 0.28) : vec3(0.95);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (dark) {
		tint = vec3(0.15, 0.28, 0.46);
	}
#endif
	ALBEDO = skin * tint;
	EMISSION = vec3(0.01, 0.55, 0.91) * (edge * 0.24 + glow);
	if (submerged) {
		ALBEDO *= vec3(0.17, 0.62, 0.82) * (0.35 + rise) * smoothstep(0.0, 0.63, clock);
		EMISSION += skin * tint * vec3(0.06, 0.2, 0.37);
		EMISSION *= (0.19 + rise) * smoothstep(0.0, 0.56, clock);
		EMISSION += vec3(0.0, 0.065, 0.11) * smoothstep(90.0, 260.0, length(VERTEX));
	} else {
		EMISSION += skin * tint * 0.3;
	}
	ROUGHNESS = 0.56;
}
