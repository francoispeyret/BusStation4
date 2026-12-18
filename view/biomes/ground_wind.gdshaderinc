// Le rayon de vue traverse une couche mince au-dessus de la facette.
// À la hauteur h, il passe en point + h * parallaxe, en mètres de parcours.
vec3 roadside_grass(vec3 paint, vec2 point, vec2 parallax, float pixel, float time) {
	float stretch = max(0.25, length(parallax));
	vec2 along = parallax / stretch;
	vec2 across = vec2(along.y, -along.x);
	// Les quatre racines voisines du milieu de la projection suffisent,
	// même avec la caméra basse. Leur position ne dépend jamais du vent.
	float spacing = 0.80;
	vec2 corner = floor((point + parallax * 0.110) / spacing);
	float aa = max(0.002, 0.60 * pixel);
	float tuft = 0.0;
	float light = 0.0;
	float contact = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 cell = corner + vec2(float(i % 2), float(i / 2));
		float seed = pigment_hash(cell);
		vec2 root = (cell + 0.74 * (vec2(seed, pigment_hash(cell + 73.1)) - 0.5)) * spacing;
		vec2 local = root - point;
		float y = dot(local, along) / stretch;
		float x = -dot(local, across);
		if ((y < -0.014 && length(local) > 0.105) || y > 0.22 || abs(x) > 0.25) {
			continue;
		}
		float size = fract(seed * 27.1);
		float presence = smoothstep(0.27, 0.68, pigment_noise(root * 0.55) + 0.52 * size - 0.26);
		contact += presence * (1.0 - smoothstep(0.0, 0.105, length(local)));
		// Trois brins effilés d'inégale hauteur. Leurs pointes suivent
		// la même rafale, avec une légère variation d'une racine à l'autre.
		float wave = sin(1.75 * time + dot(root, vec2(0.18, 0.11)) + seed * 0.56);
		float gust = sin(0.47 * time + dot(root, vec2(0.052, -0.07)));
		float bend = 0.061 * (fract(16.7 * seed) - 0.5);
		bend += dot(across, vec2(0.058, 0.032) * wave + vec2(0.036, -0.034) * gust);
		vec3 height = (0.118 + 0.100 * size) * (0.43 + 0.57 * fract(seed * vec3(4.4, 8.3, 5.2)));
		height.y = max(height.y, 0.094 + 0.101 * size);
		vec3 t = clamp(y / height, 0.0, 1.0);
		vec3 curve = t * (0.46 + 0.54 * t);
		vec3 fan = vec3(-0.054 - 0.030 * seed, 0.0, 0.092 - 0.043 * seed);
		vec3 blades = fan * (0.38 + curve) + bend * t * t;
		vec3 width = (0.012 + 0.005 * size) * (1.0 - t * t);
		vec3 cover = 1.0 - smoothstep(width - aa, width + aa, abs(x - blades));
		cover *= (1.0 - smoothstep(vec3(0.84), vec3(1.0), t)) * smoothstep(-0.014, 0.016, y);
		float weight = presence * max(cover.x, max(cover.y, cover.z));
		tuft += weight;
		light += weight * dot(cover, t) / max(0.001, cover.x + cover.y + cover.z);
	}
	vec3 base = paint * vec3(0.63, 0.79, 0.72);
	vec3 tip = paint * vec3(1.23, 1.25, 0.94) + vec3(0.122, 0.112, 0.022);
	return mix(paint * (1.0 - 0.12 * contact), mix(base, tip, light / max(tuft, 0.001)), min(tuft, 1.0));
}

// Grains étirés dans le sens du vent. La largeur du pixel adoucit les bords
// avant que les particules ne deviennent trop fines pour être visibles.
float sand_specks(vec2 point, float pixel) {
	vec2 grid = point * vec2(4.05, 5.9);
	vec2 cell = floor(grid);
	float seed = pigment_hash(cell);
	vec2 center = 0.225 + 0.55 * vec2(seed, pigment_hash(cell + 17.0));
	float radius = length((fract(grid) - center) * vec2(0.87, 1.43));
	float size = mix(0.063, 0.11, smoothstep(0.002, 0.024, pixel));
	float aa = min(0.087, pixel * 2.0);
	float grain = 1.0 - smoothstep(0.24 * size - aa, size + aa, radius);
	return grain * (0.5 + 0.5 * fract(seed * 19.7));
}

float drifting_sand(vec2 point, vec2 parallax, float pixel, float time) {
	mat2 wind = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94));
	vec2 p = wind * point;
	vec2 eye = wind * parallax;
	float flow = 1.18 * time + 0.42 * sin(1.3 * time);
	p.x += 0.14 * sin(1.65 * p.y + 0.48 * p.x - time * 1.1);
	p.y += 0.15 * sin(p.x * 0.79 + p.y * 0.66 - time * 1.83);
	// Les filets de poussière se forment et retombent plus lentement que les grains.
	vec2 plume = p - vec2(flow * 0.64, 0.0);
	float lift = 0.5 + 0.5 * sin(dot(plume, vec2(1.45, 1.63)) - time * 2.2);
	float gust = smoothstep(0.32, 0.83, pigment_noise((plume + eye * (0.12 * lift)) * vec2(0.42, 1.57)));
	float dust = pigment_noise((plume + eye * 0.05) * vec2(0.8, 6.5));
	vec2 trail = p - vec2(flow, 0.0);
	vec2 low = trail + eye * (0.013 + 0.045 * lift);
	vec2 high = p + eye * (0.06 + 0.105 * lift) - vec2(1.33 * flow, 0.20 * sin(1.7 * time));
	float grains = 0.34 * sand_specks(low, pixel) + 0.27 * sand_specks(high * 1.21, pixel * 1.21);
	grains -= 0.118 * sand_specks(trail, pixel);
	return gust * (0.019 + 0.095 * dust * lift + grains * (1.0 - smoothstep(0.024, 0.093, pixel)));
}

vec3 ground_wind(vec3 paint, vec3 point, vec2 uv, vec3 eye, vec3 up, float distance_m) {
	float incidence = dot(eye, up);
	vec2 parallax = eye.xz * up.y / max(0.28, incidence);
	float pixel = max(length(dFdx(point.xz)), length(dFdy(point.xz)));
	// Dans le village, l'accotement pavé occupe une largeur de voie entière.
	float edge = uv.y > 17.5 ? 1.0 : 0.22;
	float mask = smoothstep(edge, edge + 0.5, uv.x) * (1.0 - smoothstep(18.0, 36.0, distance_m));
	mask *= (1.0 - smoothstep(0.32, 1.9, point.y)) * smoothstep(0.70, 0.95, up.y);
	mask *= smoothstep(0.035, 0.20, incidence);
	if (uv.y > 14.5) {
		if (uv.y > 17.5) {
			mask *= smoothstep(18.12, 18.94, uv.y);
		}
		mask *= (1.0 - smoothstep(2.9, 4.2, uv.x)) * smoothstep(0.25, 0.65, length(parallax));
		pixel /= max(1.0, length(parallax));
		mask *= 1.0 - smoothstep(0.017, 0.056, pixel);
		if (mask > 0.001) {
			return mix(paint, roadside_grass(paint, point.xz, parallax, pixel, scenery_wind_time), mask);
		}
	} else {
		// UV.y vaut 13 sur les rives et 14 sur le sable sec.
		mask *= clamp(uv.y - 13.0, 0.0, 1.0) * smoothstep(0.0, 0.65, scenery_wind_time);
		mask *= 1.0 - smoothstep(0.0, 0.58, panorama_weights.z + panorama_weights.w);
		if (mask > 0.001) {
			return paint * (1.0 + mask * drifting_sand(point.xz, parallax, pixel, scenery_wind_time));
		}
	}
	return paint;
}
