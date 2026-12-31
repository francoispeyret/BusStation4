shader_type canvas_item;
render_mode unshaded;

// Repères et couleurs du montage original en pixels 1080p et en SDR 0–255.
const vec2 FRAME = vec2(1920.0, 1080.0);
const vec2 TICKET_SIZE = vec2(2172.0, 724.0);
uniform float fade = 0.0;
uniform float gain = 1.0;
uniform float zoom = 1.0;
uniform vec2 jitter = vec2(0.0);
uniform float blur = 0.0;
uniform float glow = 0.0;
uniform vec3 flare = vec3(0.0);
uniform float title_time = -1.0;
uniform sampler2D ticket : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D release_mark : source_color, filter_linear_mipmap, repeat_disable;

float bell(float x) {
	float v = 1.0 + x * x * 0.125;
	v *= v;
	v *= v;
	return 1.0 / (v * v);
}

vec3 grade(vec3 color, vec2 uv) {
	vec2 p = uv * 2.0 - 1.0;
	color *= 255.0;
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color += vec3(2.4, 4.2, 6.1) * (1.0 - smoothstep(18.0, 148.0, luma)) * smoothstep(0.0, 18.0, luma);
	color = (color - 4.1) * gain + 3.25 + vec3(1.0, 0.84, 0.68) * glow;
	float r2 = dot(p, p);
	color *= 1.0 - 0.042 * r2 - 0.015 * r2 * r2;
	if (flare.z > 0.0) {
		vec2 d = uv * FRAME - 0.5 - flare.xy;
		float energy = bell(d.x / 543.0) * bell(d.y / 366.0) + 0.44 * bell(d.x / 900.0) * bell(d.y / 48.0);
		color += vec3(248.0, 194.0, 126.0) * (flare.z * energy);
	}
	return color;
}

vec3 hash3(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yxz + 33.33);
	return fract((v.xxy + v.yxx) * v.zyx);
}

// Une étincelle par cellule pour éviter de parcourir toutes les particules à chaque pixel.
float sparks(vec2 pixel, float t, float halo) {
	float expansion = 1.0 + 0.46 * exp(-2.8 * t);
	vec2 grid = (pixel - FRAME * 0.5 - t * vec2(2.8, -20.0)) / (118.0 * expansion);
	vec3 seed = hash3(floor(grid) + 37.0);
	vec2 delta = (fract(grid) - 0.12 - 0.76 * seed.xy) * (118.0 * expansion);
	delta.x -= 7.0 * sin(seed.z * TAU + t * 0.74);
	float radius = 0.75 + 2.7 * seed.z * seed.z;
	float light = (7.0 + seed.y * 38.0) * (0.58 + 0.4 * sin(seed.x * TAU + t * 1.7) + halo);
	return light * exp(-1.35 * dot(delta, delta) / (radius * radius));
}

// Papier du jeu et deux mentions sur des lignes indépendantes de la même texture.
float release_alpha(vec2 pixel, float line, float scale, float resolution) {
	vec2 at = pixel / scale + vec2(384.0, line);
	if (at.x < 0.0 || at.x >= 768.0 || abs(at.y - line) >= 55.0) {
		return 0.0;
	}
	return textureLod(release_mark, at / vec2(768.0, 224.0), log2(2.0 * resolution / scale)).a;
}

vec3 title(vec2 uv, float resolution) {
	float t = title_time;
	vec2 pixel = uv * FRAME;
	// Les accords de la coda sont espacés de 1,33 s.
	float announce = smoothstep(1.23, 1.56, t);
	float platform = smoothstep(2.545, 2.88, t);
	float rise = smoothstep(0.73, 1.43, t);
	float entry = exp(-8.0 * t);
	float close = bell((t - 4.0) / 0.20);
	float pulse = 0.26 * bell((t - 1.33) / 0.14) + 0.14 * bell((t - 2.67) / 0.16);
	vec2 d = pixel - vec2(960.0, 491.0 - 103.0 * rise - 46.0 * entry);
	vec2 p = uv * 2.0 - vec2(1.0, 0.85);
	float back = exp(-1.65 * p.x * p.x - 2.1 * p.y * p.y);
	float halo = exp(-4.3 * t) + 0.12 * close + pulse;
	vec3 color = vec3(3.0, 7.0, 21.0) + vec3(11.0, 42.0, 65.0) * back;
	// Une trouée de lumière passe derrière le bord haut du ticket.
	vec2 sun = vec2(d.x + 210.0 - 50.0 * t, d.y + 145.0);
	float light = (0.78 + halo) * bell(sun.x / 390.0);
	color += vec3(70.0, 44.0, 13.0) * light * bell(sun.y / 141.0);
	color += vec3(58.0, 43.0, 24.0) * light * bell(sun.y / 34.0);
	color += vec3(54.0, 47.0, 27.0) * halo * back;
	color += vec3(1.0, 0.72, 0.36) * (2.85 * sparks(pixel, t, halo) + 1.22 * sparks(pixel * 1.72 + 44.0, t * 1.33, halo));

	float scale = 0.616 + 0.225 * entry - 0.038 * exp(-4.5 * t) * sin(t * 15.0) + 0.008 * t;
	float angle = -0.07 * entry + 0.014 * sin(7.5 * t) * exp(-2.2 * t);
	vec2 pos = (mat2(vec2(cos(angle), -sin(angle)), vec2(sin(angle), cos(angle))) * d) / scale + TICKET_SIZE * 0.5;
	vec2 shadow = max(abs(pos - vec2(1086.0, 410.0)) - vec2(969.0, 188.0), vec2(0.0)) / vec2(134.0, 120.0);
	color *= 1.0 - 0.59 * bell(shadow.x) * bell(shadow.y);
	if (pos.x >= 0.0 && pos.x < 2172.0 && pos.y >= 110.0 && pos.y < 610.0) {
		vec4 stamp = textureLod(ticket, pos / TICKET_SIZE, log2(resolution / scale));
		stamp.a *= smoothstep(111.0, 126.0, pos.y) * (1.0 - smoothstep(598.0, 608.0, pos.y));
		float sweep = smoothstep(0.18, 1.45, t) * 3130.0 - 420.0;
		float shine = bell((pos.x + pos.y * 0.45 - sweep) / 140.0);
		color = mix(color, stamp.rgb * 255.0 + vec3(52.0, 44.0, 32.0) * (shine + 0.76 * entry), stamp.a);
	}

	vec2 line = pixel - vec2(960.0, 658.0 + 26.0 * (1.0 - announce));
	float letters = release_alpha(line, 52.0, 1.0, resolution);
	color = mix(color, vec3(255.0, 196.0, 85.0) + vec3(0.0, 9.0, 26.0) * close, letters * announce);
	vec2 brand = pixel - vec2(960.0, 826.0 + 20.0 * (1.0 - platform));
	float steam = release_alpha(brand, 168.0, 1.14, resolution);
	color = mix(color, vec3(255.0), steam * platform);
	vec3 grain = hash3(floor(pixel));
	color += (grain.x + grain.y - 1.0) * 1.7 + (fract(grain.z + t * 17.0) - 0.5) * 1.2;
	return color;
}

void fragment() {
	vec3 color = vec3(0.0);
	if (fade > 0.0) {
		if (title_time >= 0.0) {
			color = title(UV, FRAME.x * SCREEN_PIXEL_SIZE.x);
		} else {
			vec2 uv = UV;
			vec2 texel = TEXTURE_PIXEL_SIZE;
			vec2 offset = (uv - 0.5) / zoom;
			vec2 source = clamp(0.5 + offset + jitter / FRAME, 0.5 * texel, 1.0 - 0.5 * texel);
			color = texture(TEXTURE, source).rgb;
			// En dehors des accélérations, une seule lecture de la scène suffit.
			if (blur > 0.002) {
				int rays = blur > 0.015 ? 7 : 3;
				vec2 radial = offset * FRAME / vec2(965.0, 650.0);
				float strength = min(1.0, 0.92 * dot(radial, radial));
				vec2 stride = offset * (blur * strength / float(rays));
				vec3 streak = vec3(0.0);
				for (int i = 1; i <= rays; i++) {
					vec2 tap = source - stride * float(i);
					streak += textureLod(TEXTURE, (floor(tap / texel) + 0.5) * texel, 0.0).rgb;
				}
				color = mix(color, streak / float(rays), 0.74 * strength);
			}
			color = grade(color, uv);
		}
	}
	COLOR = vec4(color * (fade / 255.0), 1.0);
}
