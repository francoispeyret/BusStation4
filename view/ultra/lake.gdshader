shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://view/sea_caustics.gdshaderinc"
uniform float elapsed;
uniform bool ocean;
void fragment() {
	vec2 p = (UV - 0.5) * 280.0;
	float sun = sea_caustics(p, elapsed);
	float ripple = sin(p.y * 1.51 + sin(p.x * 0.32 + elapsed)) * sin(p.x * 0.67 - elapsed * 1.2);
	vec3 water = mix(vec3(0.014, 0.22, 0.27), vec3(0.017, 0.57, 0.54), 0.45 + 0.38*ripple);
	water += vec3(0.25, 0.52, 0.47) * sun;
	if (ocean) {
		water *= vec3(0.39, 0.55, 0.96);
		water += vec3(0.41, 0.79, 0.96) * sea_caustics(p * 4.8, elapsed) * (0.7 + 0.3 * ripple);
	} else {
		water *= 0.5 + 0.5 * smoothstep(0.67, 1.12, length(p / vec2(23.0, 14.0)));
	}
	float far = pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.0);
	ALBEDO = mix(water, vec3(0.38, 0.77, 0.95), ocean ? far * 0.38 : far);
}
