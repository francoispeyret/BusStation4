shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float sweep;
uniform float hit;
uniform float power = 1.0;
varying float position_along_rim;
varying float beacon;

void vertex() {
	position_along_rim = INSTANCE_CUSTOM.r;
	beacon = INSTANCE_CUSTOM.g;
}

void fragment() {
	float distance_from_burst = abs(fract(position_along_rim - sweep + 0.5) - 0.5);
	float burst = 1.0 - smoothstep(0.0, 0.24, distance_from_burst);
	vec3 tint = mix(COLOR.rgb, vec3(1.0, 0.18, 0.08), hit);
	float brightness = 0.49 + 0.46 * burst + 0.23 * beacon;
	ALBEDO = tint * mix(0.15, brightness, power);
}
