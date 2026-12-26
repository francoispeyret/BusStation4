global uniform vec3 cabin_shadow_axis;
global uniform vec4 cabin_offsets;
uniform sampler2D body_map : source_color, filter_nearest, repeat_disable;
uniform float receiver_id = -1.0;
varying vec3 projected;

vec3 shadow_position(vec3 position) {
	vec3 down = cross(cabin_shadow_axis, cabin_direction);
	vec2 uv = vec2(dot(cabin_shadow_axis, position), dot(down, position)) + .5;
	return vec3(uv, body_depth(position));
}

// Filtre quadratique centré sur la position exacte du récepteur. Les poids
// passent par zéro au changement de texel, même dans un virage très lent.
vec3 weights(float t) {
	return vec3(.5 * (.5 - t) * (.5 - t), .75 - t*t, .5 * (.5 + t) * (.5 + t));
}

float body_shadow() {
	ivec2 size = textureSize(body_map, 0);
	vec2 pixel = projected.xy * vec2(size);
	ivec2 center = ivec2(floor(pixel));
	if (any(lessThan(center, ivec2(1))) || any(greaterThanEqual(center, size - 1))) {
		return 1.0;
	}
	vec2 offset = fract(pixel) - .5;
	vec3 wx = weights(offset.x);
	vec3 wy = weights(offset.y);
	// Comparer les profondeurs avant de lisser pour ne pas projeter le flanc
	// opposé du véhicule sur les commandes à travers les vitres.
	float blocked = 0.0;
	for (int y = 0; y < 3; y++) {
		for (int x = 0; x < 3; x++) {
			vec3 caster = texelFetch(body_map, center + ivec2(x-1, y-1), 0).rgb;
			float other = step(.012, abs(caster.b - receiver_id));
			blocked += wx[x] * wy[y] * other * smoothstep(.004, .018, caster.r - projected.z);
		}
	}
	// Les prolongements hors gabarit pour les écrans larges restent à l’ombre.
	vec2 edge = min(pixel, vec2(size) - pixel);
	return mix(1.0, blocked, smoothstep(2.0, 16.0, min(edge.x, edge.y)));
}
