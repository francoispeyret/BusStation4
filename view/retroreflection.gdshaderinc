// Puissance reçue par les bandes réfléchissantes dans les faisceaux des deux conducteurs.
global uniform vec4 headlight_origin;
global uniform vec3 headlight_axis;
global uniform vec4 partner_headlight_origin;
global uniform vec3 partner_headlight_axis;

float beam_return(vec3 point, vec4 origin, vec3 axis) {
	vec3 offset = point - origin.xyz;
	float distance_to_lamp = max(length(offset), 0.001);
	float cone = smoothstep(0.82, 0.965, dot(offset / distance_to_lamp, axis));
	return cone * (1.0 - smoothstep(24.0, 72.0, distance_to_lamp)) * origin.w;
}

float reflected_headlights(vec3 point) {
	return max(beam_return(point, headlight_origin, headlight_axis),
		beam_return(point, partner_headlight_origin, partner_headlight_axis));
}
