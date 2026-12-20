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
uniform sampler2D ticket : source_color, filter_linear, repeat_disable;
uniform vec3 ticket_pose;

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

vec3 title(vec2 uv) {
	float t = title_time;
	vec2 pixel = uv * FRAME - 0.5;
	vec2 d = pixel - vec2(959.5, ticket_pose.z);
	vec2 pos = vec2(dot(d, ticket_pose.xy), d.y * ticket_pose.x - d.x * ticket_pose.y) + TICKET_SIZE * 0.5;
	vec2 shadow = max(abs(pos - vec2(1086.0, 402.0)) - vec2(961.0, 187.0), vec2(0.0)) / vec2(134.0, 129.0);
	vec2 p = uv * 2.0 - vec2(1.0, 0.895);
	float back = exp(-1.61 * p.x * p.x - 1.87 * p.y * p.y);
	float halo = exp(-3.9 * t);
	vec3 color = vec3(3.2, 9.5, 16.3) + vec3(13.0, 39.0, 48.0) * back * (0.97 + 0.07 * t);
	color += vec3(27.0, 18.0, 8.0) * back * bell((d.y + 136.0) / 128.0) * (0.21 + halo);
	color += vec3(43.0, 41.0, 30.0) * halo;
	color *= 1.0 - 0.46 * bell(shadow.x) * bell(shadow.y);
	if (pos.x >= 0.0 && pos.x < 2171.0 && pos.y >= 110.0 && pos.y < 610.0) {
		vec4 stamp = textureLod(ticket, (pos + 0.5) / TICKET_SIZE, 0.0);
		stamp.a *= smoothstep(111.0, 126.0, pos.y) * (1.0 - smoothstep(598.0, 608.0, pos.y));
		float sweep = smoothstep(0.3, 1.92, t) * 3100.0 - 430.0;
		float shine = bell((pos.x + pos.y * 0.45 - sweep) / 129.0);
		shine *= smoothstep(0.2, 0.4, t) * (1.0 - smoothstep(1.68, 2.0, t));
		color = mix(color, stamp.rgb * 255.0, stamp.a);
		color += vec3(44.0, 40.0, 30.0) * stamp.a * (shine + 0.85 * exp(-13.5 * t));
	}
	vec3 grain = hash3(floor(uv * FRAME));
	color += (grain.x + grain.y - 1.0) * 1.7 + (fract(grain.z + t * 17.0) - 0.5) * 1.2;
	if (abs(d.x) >= 719.0 || abs(d.y) >= 170.0) {
		color += vec3(0.99, 0.776, 0.475) * sparks(pixel, t, halo);
	}
	return color;
}

void fragment() {
	vec3 color = vec3(0.0);
	if (fade > 0.0) {
		if (title_time >= 0.0) {
			color = title(UV);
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
