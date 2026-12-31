shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;

#include "res://view/giants/water_drops.gdshaderinc"

uniform float gravity;
// Secondes depuis l'impact et fondu de fin de saut, issus du parcours.
uniform vec2 spray_time;

void vertex() {
	vec3 velocity = INSTANCE_CUSTOM.xyz;
	float age = spray_time.x - INSTANCE_CUSTOM.w;
	if (age <= 0.0 || age >= 2.0 * velocity.y / gravity) {
		// Réduire la goutte à un point derrière la caméra, sans fragments.
		VERTEX = vec3(0.0, 0.0, 1.0);
		COLOR = vec4(0.0);
	} else {
		vec3 offset = velocity * age;
		offset.y -= 0.5 * gravity * age * age;
		velocity.y -= gravity * age;
		vec3 bead = VERTEX * (1.0 - 0.55 * smoothstep(0.1, 0.95, age));
		bead.y *= 1.0 + 0.28 * abs(velocity.y);

		// Rotation minimale de l'axe Y vers la vitesse. La composante
		// horizontale reste non nulle, même au sommet de la trajectoire.
		vec3 direction = normalize(velocity);
		vec3 axis = cross(vec3(0.0, 1.0, 0.0), direction);
		bead += cross(axis, bead + cross(axis, bead) / (1.0 + direction.y));

		// La matrice de l'instance porte l'origine et le diamètre initial.
		float diameter = length(MODEL_MATRIX[0].xyz);
		vec3 world = (MODEL_MATRIX * vec4(bead + offset / diameter, 1.0)).xyz;
		VERTEX = drop_view(world, MAIN_CAM_INV_VIEW_MATRIX, VIEW_MATRIX);
		vec3 tint = mix(vec3(114.0, 213.0, 237.0), vec3(214.0, 255.0, 255.0),
			smoothstep(0.0, 3.2, offset.y)) / 255.0;
		COLOR = vec4(tint, spray_time.y * smoothstep(0.0, 0.28, offset.y));
	}
}
