shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float sweep;
uniform float hit;
uniform float thrust;
uniform bool boss_lights = false;
uniform vec2 beacon_pulse = vec2(0.5);
varying float position_along_rim;
varying float beacon;

void vertex() {
	position_along_rim = INSTANCE_CUSTOM.r;
	beacon = INSTANCE_CUSTOM.g;
}

void fragment() {
	float distance_from_burst = abs(fract(position_along_rim - sweep + 0.5) - 0.5);
	float burst = 1.0 - smoothstep(0.0, 0.24, distance_from_burst);
	vec3 tint = COLOR.rgb;
	float brightness = 0.49 + 0.46 * burst + 0.23 * beacon;
	if (boss_lights) {
		tint = mix(vec3(0.25, 0.58, 1.0), vec3(1.0, 0.88, 0.34), beacon);
		brightness = 0.18 + 0.87 * mix(beacon_pulse.x, beacon_pulse.y, beacon);
	}
	tint = mix(tint, vec3(1.0, 0.18, 0.08), hit);
	tint = mix(tint, vec3(0.67, 0.91, 1.0), thrust * 0.78);
	ALBEDO = tint * mix(brightness, 1.24, thrust);
}
