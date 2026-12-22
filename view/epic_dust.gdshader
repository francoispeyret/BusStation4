shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

#include "res://view/paint_light.gdshaderinc"

uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 flow;
uniform vec2 road;
uniform float strength;

// Tracer le rayon entre la caméra et le premier élément opaque de la scène.
// Le centre de la boîte est l’origine de la chaussée, à la hauteur du bus.
void fragment() {
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth));
	vec4 view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(view.xyz);
	float reach = min(66.0, length(view.xyz) / max(view.w, 0.00001));
	vec3 eye = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	const int SAMPLES = 12;
	float step_size = reach / float(SAMPLES);
	float transmission = 1.0;
	vec3 scatter = vec3(0.0);
	// Les lobes des bancs accrochent la lumière au sommet et sur le bord intérieur.
	vec3 shade = pigment_rgb(vec3(0.32, 0.105, 0.17));
	vec3 light = pigment_rgb(vec3(1.0, 0.55, 0.14));
	for (int i = 0; i < SAMPLES; i++) {
		vec3 p = eye + ray * (step_size * (float(i) + 0.5));
		float side = abs(p.x + road.x * p.z);
		// Le monde défile sur Z. Le vent rabat les nuages sur les accotements.
		vec2 wind = vec2(p.x - 10.0 * flow.x, p.z - flow.y);
		float billow = textureLod(dust, wind * 0.0038 + p.y * vec2(-0.002, 0.003), 0.0).r;
		float grain = textureLod(dust, vec2(wind.x, p.y * 1.8) * 0.007 + vec2(billow * 0.06, wind.y * 0.005), 0.0).r;
		float gust = 0.62 * billow + 0.38 * grain;
		float bank = smoothstep(road.y - 1.0, road.y + 10.0, side + (gust - 0.46) * 15.0);
		float front = smoothstep(14.0, 46.0, -p.z);
		float wall = max(bank, front * 0.84);
		float peak = -5.0 + 29.0 * gust + 8.0 * wall;
		float body = smoothstep(-3.0, 3.0, peak - p.y) * smoothstep(0.26, 0.62, gust);
		float density = wall * body * (0.014 + 0.15 * gust);
		float opacity = 1.0 - exp(-step_size * strength * density);
		float warm = clamp(0.12 + 0.41 * (1.0 - bank) + 0.39 * grain + 0.26 * front, 0.0, 1.0);
		float rim = smoothstep(peak - 6.0, peak, p.y);
		vec3 color = mix(shade, light, warm * warm) + rim * vec3(0.59, 0.24, 0.075);
		scatter += transmission * opacity * color;
		transmission *= 1.0 - opacity;
	}
	ALBEDO = scatter / max(0.0001, 1.0 - transmission);
	ALPHA = 1.0 - transmission;
}
