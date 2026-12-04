shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never, blend_add;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sun_direction = vec3(0.0, 0.0, -1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

varying flat vec2 sun_uv;
varying flat float frame_fade;
varying flat float sun_radius;

const int RAY_SAMPLES = 12;
const vec2 DISK_TAPS[15] = {
	vec2(0.0), vec2(0.204, 0.000), vec2(-0.261, 0.239), vec2(0.040, -0.455),
	vec2(0.329, 0.429), vec2(-0.603, -0.107), vec2(0.571, -0.363),
	vec2(-0.191, 0.711), vec2(-0.364, -0.702), vec2(0.791, 0.289),
	vec2(-0.822, 0.339), vec2(0.396, -0.847), vec2(0.293, 0.934),
	vec2(0.0, 0.98), vec2(0.0, -0.98)
};

float open_sky(vec2 uv) {
	// La profondeur inversée vaut zéro pour le ciel, y compris en Compatibility.
	return 1.0 - step(0.0000005, textureLod(scene_depth, uv, 0.0).r);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	vec4 sun_view = VIEW_MATRIX * vec4(sun_direction, 0.0);
	vec4 sun_clip = PROJECTION_MATRIX * sun_view;
	sun_uv = 0.5 + 0.5 * sun_clip.xy / max(sun_clip.w, 0.001);
	vec2 edge = min(sun_uv, 1.0 - sun_uv);
	frame_fade = step(0.001, sun_clip.w) * smoothstep(0.0, 0.10, min(edge.x, edge.y));
	sun_radius = 0.014 * abs(PROJECTION_MATRIX[1][1]) / max(sun_clip.w, 0.001);
}

void fragment() {
	vec2 aspect = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 offset = (SCREEN_UV - sun_uv) * aspect;
	float radius = length(offset);
	if (frame_fade <= 0.0 || radius >= 0.68) {
		discard;
	}
	// Répartir les mesures sur le disque pour fondre l'occlusion par le relief.
	vec2 disk = sun_radius / aspect;
	float source = 0.0;
	for (int i = 0; i < DISK_TAPS.length(); i++) {
		source += open_sky(sun_uv + disk * DISK_TAPS[i]);
	}
	source /= float(DISK_TAPS.length());
	if (source <= 0.0) {
		discard;
	}
	// Les silhouettes interrompent les rayons qui pointent vers le soleil.
	float transmission = 0.0;
	for (int i = 0; i < RAY_SAMPLES; i++) {
		float progress = (float(i) + 0.5) / float(RAY_SAMPLES);
		transmission += open_sky(mix(SCREEN_UV, sun_uv, progress));
	}
	transmission /= float(RAY_SAMPLES);
	float angle = atan(offset.y, offset.x + 0.00001);
	float spread = smoothstep(0.45, 0.98, cos(13.0 * angle + 0.55 * sin(5.0 * angle)));
	float streaks = smoothstep(0.58, 0.99, cos(23.0 * angle - 0.68 * sin(7.0 * angle)));
	float fan = 0.5 + 0.5 * cos(3.0 * angle + 0.9 * sin(2.0 * angle + 0.4));
	float reach = smoothstep(sun_radius, 2.8 * sun_radius, radius)
		* (1.0 - smoothstep(0.15, mix(0.33, 0.68, fan), radius));
	float shafts = (0.17 * spread + 0.065 * streaks) * reach * transmission * transmission;
	shafts *= mix(0.32, 1.0, open_sky(SCREEN_UV));
	float glare = 0.34 * exp(-270.0 * radius * radius) + 0.13 * exp(-38.0 * radius * radius);
	glare *= 1.0 - smoothstep(0.27, 0.68, radius);
	ALBEDO = vec3(1.0, 0.76, 0.46);
	ALPHA = strength * frame_fade * source * (shafts + glare);
}
