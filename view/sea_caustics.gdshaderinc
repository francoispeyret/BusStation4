// Deux trains d'ondes déforment le même réseau sur la mer et sous la Baleine.
const float SEA_CAUSTIC_SCALE = 4.0;

float sea_caustics(vec2 point, float seconds) {
	vec2 p = point / SEA_CAUSTIC_SCALE;
	vec2 q = p + 0.53 * sin(p.yx * 1.14 + seconds * vec2(0.52, -0.36));
	vec3 waves = sin(vec3(q.x, 0.53 * q.x + q.y, 0.73 * q.y - q.x)
		+ seconds * vec3(0.19, -0.27, 0.17));
	// Les crêtes se rejoignent là où les deux ondes dominantes s'équilibrent.
	float top = max(waves.x, max(waves.y, waves.z));
	float second = max(min(waves.x, waves.y), min(waves.z, max(waves.x, waves.y)));
	float line = top - second;
	float width = max(fwidth(line), 0.035);
	return (1.0 - smoothstep(0.012, 0.17 + width, line)) * (1.0 - smoothstep(0.28, 1.0, width));
}
