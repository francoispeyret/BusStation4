shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 span;
uniform float opacity;
uniform float flash;
uniform float width_scale = 1.0;

varying float distance_along;
varying float wake_length;

void vertex() {
	vec3 axis = (MODELVIEW_MATRIX * vec4(span, 0.0)).xyz;
	vec3 center = MODELVIEW_MATRIX[3].xyz + axis * UV.y;
	// La tangente projetée maintient le ruban de face, même lorsqu'il fuit vers l'horizon.
	vec2 tangent = axis.xy * -center.z + center.xy * axis.z;
	vec2 across = vec2(-tangent.y, tangent.x) / max(length(tangent), 0.0001);
	float depth = max(-center.z, 1.0);
	float radius = max(mix(3.2, 1.65, UV.y), 0.011 * depth) * width_scale;
	VERTEX = center + vec3(across * (2.0 * UV.x - 1.0) * min(radius, 18.0), 0.0);
	wake_length = length(span);
	distance_along = UV.y * wake_length;
}

void fragment() {
	float across = 2.0 * UV.x - 1.0;
	float squared = across * across;
	float core = exp(-115.0 * squared);
	float glow = exp(-5.3 * squared) * (1.0 - smoothstep(0.70, 1.0, abs(across)));
	float strand = abs(across) - 0.26 - 0.045 * sin(distance_along * 0.10);
	float strands = exp(-105.0 * strand * strand);
	float hot = exp(-distance_along * 0.015);
	vec3 light = mix(vec3(0.23, 0.60, 1.0), vec3(1.0, 0.72, 0.27), 0.74 * hot);
	ALBEDO = mix(light, vec3(0.94, 0.98, 1.0), core * 0.88);
	float origin = smoothstep(0.0, min(5.0, 0.20 * wake_length), distance_along);
	float tip = 1.0 - smoothstep(0.91, 1.0, UV.y);
	float pulse = 0.9 + flash * hot * 0.32;
	ALPHA = min(1.0, (0.76 * core + 0.28 * glow + 0.13 * strands) * pulse) * origin * tip * opacity;
}
