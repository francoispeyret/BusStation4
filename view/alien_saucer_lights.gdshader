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
varying vec2 deck;

void vertex() {
	deck = VERTEX.xz;
}

void fragment() {
	vec3 tint = COLOR.rgb;
	if (emitter) {
		vec3 beam = boss_lights ? vec3(0.42, 0.63, 1.0) : vec3(0.26, 1.0, 0.61);
		tint = mix(tint * 0.94, mix(beam, vec3(1.0), tint.r), charge);
	} else {
		// Les bandes convergent des deux flancs vers le nez. Le médaillon dépasse
		// les phares (Z = 7,34 m) et reste lisible entre les deux impulsions.
		float phase = (deck.y + 7.2 - abs(deck.x) * 0.6) / 22.0;
		float dist = abs(fract(phase - sweep + 0.5) - 0.5);
		float burst = 1.0 - smoothstep(0.0, 0.16, dist);
		if (deck.y > 7.5) {
			tint = mix(tint, vec3(0.23, 0.89, 1.0), charge);
			tint *= 1.04 + 0.14 * burst;
		} else if (boss_lights) {
			float pulse = mix(beacon_pulse.y, beacon_pulse.x, smoothstep(-1.5, 1.5, deck.x));
			tint *= 0.72 + 0.36 * pulse + 0.18 * burst;
		} else {
			tint *= 0.94 + 0.20 * burst;
		}
	}
	tint = mix(tint, vec3(1.0, 0.18, 0.08), hit);
	tint = mix(tint, vec3(0.70, 0.95, 1.0), thrust * 0.78);
	ALBEDO = pigment_rgb(tint) * (1.0 + 0.38 * charge + 0.28 * thrust);
}
