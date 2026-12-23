shader_type spatial;
render_mode unshaded, shadows_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform float sweep;
uniform float hit;
uniform float thrust;
uniform float charge;
uniform bool emitter = false;
uniform bool boss_lights = false;
uniform vec2 beacon_pulse = vec2(0.5);
varying vec2 radial;

void vertex() {
	radial = vec2(VERTEX.x, VERTEX.z / 0.86);
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (emitter) {
		vec3 beam = boss_lights ? vec3(0.42, 0.63, 1.0) : vec3(0.26, 1.0, 0.61);
		tint = mix(tint * 0.94, mix(beam, vec3(1.0), tint.r), charge);
	} else {
		// Angle sur l’ellipse, sans discontinuité de luminosité à l'arrière.
		float angle = atan(radial.y, radial.x) / TAU;
		float distance_to_burst = abs(fract(angle - sweep + 0.5) - 0.5);
		float burst = 1.0 - smoothstep(0.0, 0.22, distance_to_burst);
		float warm = step(0.8, tint.r);
		float pulse = mix(beacon_pulse.x, beacon_pulse.y, warm);
		if (boss_lights) {
			vec3 blue = mix(vec3(0.06, 0.46, 1.0), vec3(0.39, 0.91, 1.0), tint.r * 2.0);
			tint = mix(blue, tint, warm);
		}
		tint *= boss_lights ? 0.65 + 0.37 * pulse + 0.15 * burst : 0.88 + 0.27 * burst;
	}
	tint = mix(tint, vec3(1.0, 0.18, 0.08), hit);
	tint = mix(tint, vec3(0.70, 0.95, 1.0), thrust * 0.78);
	ALBEDO = pigment_rgb(tint) * (1.0 + 0.38 * charge + 0.28 * thrust);
}
