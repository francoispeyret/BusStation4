shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_add;

uniform float strength = 1.0;
uniform vec4 halo : source_color = vec4(0.0);
varying float distance_along;

void vertex() {
	distance_along = 0.5 - VERTEX.y / 21.0;
	if (halo.a > 0.0) {
		MODELVIEW_MATRIX = mat4(1.0);
		MODELVIEW_MATRIX[3] = VIEW_MATRIX * MODEL_MATRIX[3];
	}
}

void fragment() {
	float taper = 1.0 - smoothstep(0.025, 1.0, distance_along);
	float soft_edge = smoothstep(0.0, 0.42, abs(dot(VIEW, NORMAL)));
	ALBEDO = mix(vec3(1.0, 0.87, 0.58), vec3(0.68, 0.81, 1.0), distance_along);
	ALPHA = strength * taper * taper * soft_edge;
	if (halo.a > 0.0) {
		float r = 2.0 * length(UV - vec2(0.5));
		float falloff = 1.0 - smoothstep(0.0, 1.0, r);
		ALBEDO = halo.rgb;
		ALPHA = strength * falloff * falloff;
	}
}
