shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

uniform float tip_z;
uniform bool reduced;
global uniform float course_paint_scroll;
global uniform float scenery_wind_time;
varying vec3 grain;
varying float fresh;
varying float behind;

void vertex() {
	// La poudre gonfle au contact du sol puis se tasse sur quelques mètres.
	behind = VERTEX.z - tip_z;
	float growth = smoothstep(0.0, 1.9, behind);
	fresh = growth * (1.0 - smoothstep(1.9, 6.4, behind));
	float lift = reduced ? 0.0 : 0.25 * fresh;
	VERTEX.y = mix(-0.06, VERTEX.y, growth) + max(VERTEX.y, 0.0) * lift;
	grain = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	if (behind < 0.0) discard;
	vec3 ice = pigment_rgb(COLOR.rgb);
	// Les cristaux sont attachés à la crête et n'avancent pas avec la caméra.
	vec2 p = grain.xz * vec2(3.2, 2.6);
	vec2 cell = floor(p);
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	h = fract((h.xxy + h.yzz) * h.zyx);
	float radius = length(fract(p) - (0.18 + 0.64 * h.xy));
	float sparkle = 1.0 - smoothstep(0.014, 0.09, radius);
	sparkle *= smoothstep(0.52, 1.02, grain.y) * (1.0 - smoothstep(12.0, 34.0, length(VERTEX)));
	float glint = reduced ? 0.0 : smoothstep(0.87, 1.0, sin(h.z * 6.283 + 2.6 * scenery_wind_time));
	ALBEDO = ice;
	ROUGHNESS = 1.0;
	float bounce = OUTPUT_IS_SRGB ? 0.46 : 0.21;
	EMISSION = ice * (bounce + 0.19 * fresh) + vec3(0.79, 0.93, 1.0) * sparkle * glint;
	FOG = course_fog(VERTEX);
}
