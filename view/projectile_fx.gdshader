shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://view/paint_light.gdshaderinc"

// Les formes partagent un lot. Le ruban suit l’axe Z du segment,
// les ondes épousent le plan local XZ et les lueurs font face à la caméra.
varying flat float form;
varying vec4 tint;

void vertex() {
	form = INSTANCE_CUSTOM.x;
	float radius = INSTANCE_CUSTOM.y;
	tint = vec4(pigment_rgb(COLOR.rgb), COLOR.a);
	vec2 p = UV * 2.0 - 1.0;
	vec3 center = MODELVIEW_MATRIX[3].xyz;
	if (form == 1.0 || form == 4.0) {
		if (form == 4.0) {
			// Raccorder les largeurs et l'opacité pour prolonger les deux liserés.
			radius = mix(radius, INSTANCE_CUSTOM.z, UV.x);
			tint.a = mix(tint.a, INSTANCE_CUSTOM.w, UV.x);
		}
		vec3 axis = MODELVIEW_MATRIX[2].xyz;
		vec2 tangent = axis.xy * -center.z + center.xy * axis.z;
		vec2 normal = vec2(-tangent.y, tangent.x) / max(length(tangent), 0.0001);
		VERTEX = center + p.x * (form == 4.0 ? 0.50 : 0.54) * axis + vec3(normal * radius * p.y, 0.0);
	} else if (form == 2.0) {
		VERTEX = (MODELVIEW_MATRIX * vec4(p.x * radius, 0.0, p.y * radius, 1.0)).xyz;
	} else {
		VERTEX = center + vec3(p * radius, 0.0);
	}
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float r = length(p);
	float core = 0.0;
	float light = 0.0;
	if (form == 4.0) {
		// Ombre opaque cerclée de braises, sans cœur blanc.
		float rim = smoothstep(0.18, 0.55, p.y);
		ALBEDO = mix(vec3(0.006, 0.001, 0.014), tint.rgb * 2.0, rim);
		ALPHA = tint.a * (1.0 - smoothstep(0.54, 1.0, p.y));
	} else if (form == 1.0) {
		core = exp(-40.0 * p.y * p.y);
		light = (0.46 * exp(-4.0 * p.y * p.y) + 0.52 * core) * (1.0 - smoothstep(0.84, 1.0, p.x));
	} else if (form == 2.0) {
		core = 1.0 - smoothstep(0.015, 0.05, abs(0.89 - r));
		float ticks = step(0.28, fract(atan(p.y, max(p.x, 0.0001)) * 36.0 / TAU));
		float inner = 1.0 - smoothstep(0.006, 0.038, abs(0.75 - r));
		light = core + 0.78 * ticks * inner + 0.41 * exp(-15.0 * abs(r - 0.88));
	} else {
		light = exp(-4.6 * r * r) * (1.0 - smoothstep(0.72, 1.0, r));
		if (form == 3.0) {
			core = exp(-28.0 * r * r);
			light += exp(-98.0 * min(p.x, p.y) * r) * (1.0 - smoothstep(0.09, 1.0, r));
		}
	}
	if (form != 4.0) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ALBEDO = tint.rgb * 1.15 + vec3(0.36 * core);
#else
		ALBEDO = tint.rgb * 1.75 + vec3(0.7 * core);
#endif
		ALPHA = clamp(tint.a * light, 0.0, 1.0);
	}
}
