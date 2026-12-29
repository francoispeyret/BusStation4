shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha, skip_vertex_transform;

#include "res://view/paint_light.gdshaderinc"

varying flat vec4 pattern;
varying flat vec4 tint;

void vertex() {
	// Motif, nombre de branches, fraction de tour et épaisseur.
	pattern = INSTANCE_CUSTOM;
	tint = vec4(pigment_rgb(COLOR.rgb), COLOR.a);
	if (pattern.x < 0.10) {
		// Étoiles et traits restent lisibles même si la caméra pivote.
		vec2 size = vec2(length(MODELVIEW_MATRIX[0].xyz), length(MODELVIEW_MATRIX[1].xyz));
		float a = pattern.z * TAU;
		mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(turn * (VERTEX.xy * size), 0.0);
	} else if (pattern.x < 0.25) {
		// Ruban parallèle à la trajectoire, tranchant orienté vers la caméra.
		vec3 center = MODELVIEW_MATRIX[3].xyz;
		vec3 axis = MODELVIEW_MATRIX[2].xyz;
		vec2 tangent = axis.xy * -center.z + center.xy * axis.z;
		vec2 normal = vec2(-tangent.y, tangent.x) / max(length(tangent), 0.0001);
		vec2 offset = normal * VERTEX.y * length(MODELVIEW_MATRIX[1].xyz);
		VERTEX = center + 1.01 * VERTEX.x * axis + vec3(offset, 0.0);
	} else {
		VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core;
	float glow;
	if (pattern.x < 0.10) {
		// Un diamant à quatre branches, serti dans un halo doux.
		float cross_distance = abs(p.x * p.y) * 7.0 + r;
		core = 1.0 - smoothstep(0.50, 0.87, cross_distance);
		glow = pow(max(1.0 - r, 0.0), 2.0);
	} else if (pattern.x < 0.25) {
		float fade = mix(1.0, UV.x, pattern.y);
		float edge = abs(p.y) / max(fade, 0.01);
		core = fade * (1.0 - smoothstep(0.11, 0.32, edge));
		glow = fade * (1.0 - smoothstep(0.12, 1.0, edge));
	} else if (pattern.x < 0.4) {
		// Plume facettée, de l’attache à la pointe de l’aile.
		float edge = abs(p.y) + abs(p.x + 0.32) * 0.53;
		float aa = max(fwidth(edge), 0.005);
		core = (1.0 - smoothstep(0.66 - aa, 0.66 + aa, edge)) * (p.y < 0.0 ? 0.92 : 0.62);
		glow = 0.72 * (1.0 - smoothstep(0.2, 1.0, edge));
	} else {
		float angle = atan(p.y, p.x + 0.00001) / TAU;
		float count = round(pattern.y * 32.0);
		float phase = angle * count + pattern.z;
		float distance_to_ring = abs(r - 0.82);
		float width = pattern.w * 0.10;
		float aa = max(fwidth(r), 0.002);
		float arc = (count < 0.5) ? 1.0 : smoothstep(0.15, 0.26, fract(phase));
		core = (1.0 - smoothstep(width, width + aa, distance_to_ring)) * arc;
		float halo = 1.0 - smoothstep(0.0, 0.17, distance_to_ring);
		glow = halo * halo * (0.25 + 0.75 * arc);
		if (pattern.x > 0.75) {
			// Les filets du vortex se resserrent au centre du cercle.
			float spiral = fract(phase + 2.3 * r);
			float falloff = smoothstep(0.0, 0.32, r) * (1.0 - smoothstep(0.46, 0.85, r));
			glow += (0.15 + 0.72 * pow(spiral, 4.0)) * falloff;
			core += 0.76 * smoothstep(0.91, 1.0, spiral) * falloff;
		}
	}
	// Un cœur coloré se détache du bitume au soleil. Seul le halo est additif.
	float strength = tint.a * smoothstep(0.5, 5.0, -VERTEX.z);
	ALPHA = core * strength * 0.87;
	ALBEDO = ((tint.rgb + vec3(0.16)) * core + tint.rgb * glow * 0.81) * strength;
}
