shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

#include "res://ui/cockpit/lighting.gdshaderinc"

uniform vec2 extent;
uniform float approach;

void vertex() {
	daylight = direct_light();
}

void fragment() {
	// Le verre occupe seulement la baie entre les deux montants.
	vec2 p = (UV - .5) * extent;
	float side = .5 * extent.x - abs(p.x);
	float bottom = (1.0 - UV.y) * extent.y;
	float head = UV.y * extent.y;
	float seal = min(side - .45 + .058 * p.y, min(head - .4, bottom - .08));
	float edge = 1.0 - smoothstep(.0, .66, seal);

	// Les reflets des baies latérales glissent dans le virage. La partie
	// centrale reste transparente pour conserver les détails de la route.
	float strip = abs(p.x - p.y * .37 - cabin_direction.x * .72);
	float shine = smoothstep(5.15, 5.55, strip) * (1.0 - smoothstep(6.7, 7.5, strip));
	shine += .54 * smoothstep(4.63, 4.69, strip) * (1.0 - smoothstep(4.80, 4.91, strip));
	float sky = .085 * shine * smoothstep(.1, 4.0, bottom);
	float dash = .10 * (1.0 - smoothstep(.1, .95, bottom));
	float sun = pow(max(dot(normalize(vec3(p.x, 1.53 - p.y, -8.85)), cabin_direction), 0.0), 16.0);
	float flash = sun * .10 * daylight.r;
	float shade = .24 * edge;
	float opacity = shade + sky + dash + flash;
	vec3 glass = (sky * (cabin_sky + .25 * daylight) + flash * daylight
		+ dash * vec3(.45, .09, .065) * (cabin_ambient + .46 * daylight)) / max(opacity, .001);
	ALBEDO = OUTPUT_IS_SRGB ? pow(glass, vec3(1.0 / 2.2)) : glass;
	ALPHA = opacity * (1.0 - smoothstep(.0, .52, approach));
}
