shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

uniform float strength = 1.0;
varying flat vec3 footprint;
varying vec2 local_xz;

void vertex() {
	// Les deux rayons sont en mètres. Seule la caisse demande une marge de pénombre.
	footprint = INSTANCE_CUSTOM.xyz;
	VERTEX.xz *= footprint.xy + vec2(1.0 - footprint.z);
	local_xz = VERTEX.xz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= course_drop(world, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	float shade;
	if (footprint.z > 0.5) {
		float r = length(local_xz / footprint.xy);
		shade = 0.49 * (1.0 - smoothstep(0.08, 0.50, r))
			+ 0.22 * (1.0 - smoothstep(0.0, 1.0, r));
	} else {
		// Distance signée au contour arrondi du bas de caisse.
		vec2 d = abs(local_xz) - footprint.xy + vec2(0.42);
		float edge = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - 0.42;
		shade = 0.32 * (1.0 - smoothstep(-0.57, 0.58, edge))
			+ 0.10 * (1.0 - smoothstep(-0.85, 0.94, edge));
	}
	ALBEDO = pigment_rgb(vec3(0.012, 0.011, 0.029));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// En linéaire l’empreinte absorbe une fraction de la lumière incidente.
	shade *= 2.0 - shade;
#endif
	ALPHA = strength * shade * (1.0 - course_fog(VERTEX).a);
}
