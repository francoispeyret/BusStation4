// Dimensions de sortie en pixels, puis compteur d'images en deux mots entiers.
global uniform ivec4 shadow_grain_frame;

float shadow_grain(vec2 screen_uv) {
	uvec2 cell = uvec2(floor(screen_uv * vec2(shadow_grain_frame.xy)));
	uint hash = (cell.x * 1597334677u) ^ (cell.y * 3812015801u);
	hash = (hash ^ uint(shadow_grain_frame.z)) * 747796405u + uint(shadow_grain_frame.w);
	hash = (hash ^ (hash >> 16u)) * 2246822519u;
	hash = (hash ^ (hash >> 13u)) * 3266489917u;
	hash ^= hash >> 16u;
	return float(hash >> 8u) / 16777216.0 - 0.5;
}
