shader_type spatial;
render_mode cull_disabled, fog_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

uniform float roughness;
uniform float metallic;
uniform vec4 glow : source_color;
uniform float energy;
uniform float flash = 0.0;
uniform float opacity = 1.0;

void vertex() {
	// Les aplats du GLB sont linéaires.
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb * 12.92, 1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), COLOR.rgb));
	}
}

void fragment() {
	// Fondu tramé à l'envol, sans trier les pièces transparentes du camion.
	if (opacity < 1.0 && fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.005838)))) > opacity) {
		discard;
	}
	vec4 haze = course_fog(VERTEX);
	// Conserver les couleurs du hayon à la distance de poursuite dans la tempête.
	float mist = haze.a * mix(0.16, 1.0, smoothstep(56.0, 115.0, length(VERTEX)));
	vec3 paint = mix(COLOR.rgb, vec3(1.0, 0.045, 0.015), flash);
	ALBEDO = paint * (1.0 - mist);
	ROUGHNESS = roughness;
	METALLIC = metallic;
	float bounce = OUTPUT_IS_SRGB ? 0.41 : 0.20;
	EMISSION = mix(glow.rgb * energy + paint * (bounce + flash), haze.rgb, mist);
}
