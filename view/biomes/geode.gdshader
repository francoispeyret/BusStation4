shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"
#include "res://view/oil_brush.gdshaderinc"

uniform int kind = 0;
global uniform float course_paint_scroll;
global uniform float scenery_wind_time;
varying vec3 stone;

void vertex() {
	stone = VERTEX - vec3(0.0, 0.0, course_paint_scroll);
	if (kind == 2) {
		// 35 % en attente, chute libre, pause pendant le remous.
		float age = fract(0.145 * scenery_wind_time + UV.x / 255.0);
		float fall = clamp((age - 0.35) / 0.37, 0.0, 1.0);
		VERTEX.y = age < 0.72 ? mix(VERTEX.y, -0.78, fall * fall) : -1.15;
	}
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec3 base = painted_oil(COLOR.rgb, UV2);
	float edge = max(0.0, 1.0 - abs(dot(VIEW, NORMAL)));
	vec3 glow;
	if (kind == 1) {
		// La teinte appartient à chaque facette, les reflets traversent
		// plusieurs faces d’un même prisme pour donner de la profondeur.
		float fold = dot(stone, vec3(0.36, 0.14, 0.47));
		fold += 0.28 * sin(stone.x * 2.67 - stone.y * 0.57 + stone.z * 1.12);
		float core = smoothstep(-0.57, 0.97, sin(fold) + 0.26 * cos(fold * 4.1));
		float glint = pow(max(0.0, sin(1.7 * fold + 0.36 * scenery_wind_time)), 14.0);
		vec3 hue = mix(base, vec3(1.0, 0.87, 1.0), core * 0.42 + 0.19 * glint);
		glow = hue * (0.65 + 0.22 * core + 0.34 * pow(edge, 5.0));
		glow += vec3(0.17, 0.37, 0.46) * (1.0 - smoothstep(0.0, 4.0, stone.y));
	} else if (kind == 2) {
		glow = vec3(0.76, 0.91, 1.0);
	} else {
		// Retours des bouquets cyan et violets sur les parois de la galerie.
		float blue = 0.5 + 0.5 * cos(0.08726646 * (stone.z + 6.0));
		float shaft = smoothstep(-0.79, 0.99, sin(0.10 * stone.z + 0.11 * stone.y + 0.091 * stone.x));
		shaft *= (1.0 - 0.71 * smoothstep(13.0, 36.0, stone.y));
		glow = base * (0.49 + 0.24 * shaft);
		glow += mix(vec3(0.28, 0.031, 0.23), vec3(0.03, 0.27, 0.45), blue) * shaft * 0.71;
		float ribbon = 0.53 * stone.y + 0.14 * stone.z + 0.055 * stone.x;
		float band = (1.0 - smoothstep(0.0, 0.8, abs(sin(0.5 * ribbon)))) * pow(shaft, 3.0);
		band *= smoothstep(0.42, 0.92, sin(stone.z * 0.039 + 0.16 * stone.x));
		glow += band * (0.082 + 0.076 * cos(5.5 * ribbon + vec3(0.0, 2.094, 4.19)));
	}
	ALBEDO = pigment_rgb(base) * 0.42;
	EMISSION = pigment_rgb(glow);
	ROUGHNESS = 1.0;
	FOG = course_fog(VERTEX);
}
