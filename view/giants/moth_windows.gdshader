shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;
uniform float office_y;
varying float height;

void vertex() {
	height = VERTEX.y;
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec2 uv = UV - vec2(0.0, 16.0);
	bool lounge = abs(height - office_y) < 1.4;
	float lit = lounge ? 0.30 + 0.70 * smoothstep(0.0, 0.60, fixture_light) : fixture_light;
	vec3 glass = vec3(0.28, 0.40, 0.49);
	ALBEDO = glass * (1.0 - lit);
	ROUGHNESS = 0.9;
	vec3 light = COLOR.rgb * mix(1.0, 0.60, uv.y);
	if (lounge) {
		// Le linteau, la lumière du plafond et le bord du bureau se voient
		// en contre-plongée dans chacune des baies de l’étage panoramique.
		light = mix(vec3(0.86, 0.27, 0.10), COLOR.rgb * 1.15, smoothstep(0.0, 0.72, uv.y));
		light *= 1.0 - 0.44 * smoothstep(0.73, 0.78, uv.y);
		float panel = abs(uv.x - 0.5) + 2.7 * abs(uv.y - 0.83);
		light += vec3(0.68, 0.66, 0.49) * (1.0 - smoothstep(0.30, 0.35, panel));
		light *= mix(0.30, 1.0, smoothstep(0.11, 0.14, uv.y));
	}
	float edge = lounge ? min(uv.x, 1.0 - uv.x) : abs(uv.x - 0.5);
	float mullion = smoothstep(0.008, 0.02 + fwidth(uv.x), edge);
	EMISSION = glass * 0.28 * (1.0 - lit) + light * lit * mix(0.38, 1.0, mullion);
	FOG = scenery_fog(VERTEX, height);
}
