#include "res://view/shadow_grain.gdshaderinc"

// Coordonnées XZ du bus, puis direction de son arrière sur le plan de la route.
uniform vec4 coach_pose;
// Demi-largeur, demi-longueur, hauteur du châssis, opacité de la carrosserie.
uniform vec4 coach_shape;
// Demi-voie et positions longitudinales des essieux dans le repère du modèle.
uniform vec4 coach_axles;

float coach_shade(vec3 world, vec2 screen_uv) {
	vec2 delta = world.xz - coach_pose.xy;
	if (coach_shape.w <= 0.0 || max(abs(delta.x), abs(delta.y)) > coach_shape.y + 8.0) {
		return 0.0;
	}
	vec2 rear = coach_pose.zw;
	vec2 local = vec2(dot(delta, vec2(rear.y, -rear.x)), dot(delta, rear));
	float height = max(0.0, coach_shape.z - world.y);
	float penumbra = 1.60 + min(height * 0.52, 4.5);
	// Distance signée à la silhouette arrondie du châssis, en mètres.
	vec2 edge = abs(local) - coach_shape.xy + 0.55;
	float outline = length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - 0.55;
	float body = (1.0 - smoothstep(-penumbra * 0.72, penumbra, outline)) / (1.0 + height * 0.28);
	float axle = min(min(abs(local.y - coach_axles.y), abs(local.y - coach_axles.z)), abs(local.y - coach_axles.w));
	vec2 tyre_dist = vec2((abs(local.x) - coach_axles.x) / 0.40, axle / 0.62);
	float tyre = (1.0 - smoothstep(0.05, 1.0, length(tyre_dist))) * (1.0 - smoothstep(0.08, 0.60, height));
	float shade = 0.67 * body + 0.16 * tyre;
	float coverage = 1.0 - smoothstep(0.12, 0.85, world.y - coach_shape.z);
	return clamp(shade * (1.0 + 0.64 * shadow_grain(screen_uv)) * coverage * coach_shape.w, 0.0, 0.92);
}
