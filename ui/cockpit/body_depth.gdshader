shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/body_depth.gdshaderinc"

uniform float caster_id = 0.0;
uniform bool key_strip = false;
varying vec3 position_in_bus;

void vertex() {
	position_in_bus = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 projected = position_in_bus;
	if (CAMERA_VISIBLE_LAYERS == 2u) {
		projected.xy = bounce_plane(projected);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(projected, 1.0);
}

void fragment() {
	if (key_strip && strip_margin(position_in_bus.xy) < .0) {
		discard;
	}
	ALBEDO = clamp(vec3(body_depth(position_in_bus), position_in_bus.z / 8.0, caster_id), .0, 1.0);
}
