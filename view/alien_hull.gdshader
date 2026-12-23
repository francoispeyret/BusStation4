shader_type spatial;

#include "res://view/paint_light.gdshaderinc"

varying vec3 fill;

void vertex() {
	// Conserver la livrée lisible sous le ciel d’orage de Mésa, y compris au ras du disque.
	float key = max(0.0, dot(NORMAL, normalize(vec3(-0.45, 0.67, 0.81))));
	float bounce = max(-NORMAL.y, 0.0);
	fill = vec3(0.40, 0.44, 0.54) + key * vec3(0.24, 0.18, 0.10)
		+ bounce * vec3(0.10, 0.14, 0.19);
}

void fragment() {
	ALBEDO = pigment_rgb(COLOR.rgb);
	EMISSION = pigment_rgb(COLOR.rgb * fill);
	ROUGHNESS = UV.x;
	METALLIC = UV.y;
}
