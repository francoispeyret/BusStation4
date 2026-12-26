shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/body_depth.gdshaderinc"

varying vec3 position_in_bus;

void vertex() {
	position_in_bus = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(clamp(body_depth(position_in_bus), 0.0, 1.0));
}
