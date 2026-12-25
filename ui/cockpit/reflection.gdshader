shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/lighting.gdshaderinc"

uniform sampler2D portraits : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 crop;

void vertex() {
	daylight = direct_light();
}

void fragment() {
	vec2 p = UV - 0.5;
	vec3 face = texture(portraits, crop.xy + vec2(-p.x, p.y) * crop.zw).rgb;
	if (OUTPUT_IS_SRGB) {
		face = pow(face, vec3(2.2));
	}
	float shade = smoothstep(0.10, 0.42, dot(p, p));
	float u = UV.x + p.y * 0.19 - cabin_direction.x * .065;
	float sky = (1.0 - smoothstep(0.13, 0.14, u)) * (1.0 - UV.y);
	sky += smoothstep(0.81, 0.82, u) * (1.0 - smoothstep(0.88, 0.89, u));
	sky += 0.6 * smoothstep(0.91, 0.915, u) * (1.0 - smoothstep(0.93, 0.935, u));
	vec3 glass = face * (.25 + cabin_ambient * 1.52 + daylight * (.26 + .22 * p.x * cabin_direction.x));
	glass += (cabin_sky * .32 + .04 * daylight) * sky + cabin_sky * .022;
	glass *= 1.0 - shade * .52;
	ALBEDO = OUTPUT_IS_SRGB ? pow(glass, vec3(1.0 / 2.2)) : glass;
}
