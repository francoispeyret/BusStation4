shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

#include "res://view/paint_light.gdshaderinc"
#include "res://view/biomes/course_projection.gdshaderinc"

uniform bool on_course = false;

global uniform float fixture_light;
uniform float opacity = 0.0;
uniform vec4 reflection : source_color;
varying vec3 pane_point;
varying vec3 pane_normal;

void vertex() {
	pane_point = VERTEX;
	pane_normal = NORMAL;
	// Les abribus suivent le dénivelé visuel de la chaussée, les vitres de cabine restent locales.
	if (on_course) {
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		VERTEX.y -= course_drop(world, MAIN_CAM_INV_VIEW_MATRIX);
	}
}

void fragment() {
	// La lueur est solidaire de la caisse. La bande de ciel se déplace avec le regard.
	float side = step(0.65, abs(pane_normal.x));
	float u = mix(pane_point.x, pane_point.z, side);
	vec3 sky = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	float line = 0.39 + 0.22 * sky.x + 0.11 * sky.z;
	float ridge = 0.06 * sin(sky.x * 17.0 + sky.z * 11.0) + 0.022 * sin(sky.x * 44.0);
	float band = 1.0 - smoothstep(0.0, 0.33, abs(sky.y + line + ridge));
	float cell = fract(u * 0.78 + 0.5) - 0.5;
	float bulb = length(vec2(cell, pane_point.y - 2.06));
	float glow = 0.69 * exp(-6.0 * bulb) + 0.32 * (1.0 - smoothstep(0.0, 0.085, bulb));
	vec3 cabin = fixture_light * vec3(1.0, 0.48, 0.12) * glow * side;
	// Le ciel provient déjà d’une couleur source, seule l’ampoule est additive.
	ALBEDO = reflection.rgb * band * 0.37 + reflected_energy(cabin);
	ALPHA = opacity;
	if (on_course) {
		ALBEDO += reflection.rgb * 0.11 * (1.0 - 0.8 * fixture_light);
		ALPHA *= 1.0 - course_fog(VERTEX).a;
	}
}
