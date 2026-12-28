shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, blend_premul_alpha;

#include "res://view/paint_light.gdshaderinc"

uniform float progress : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	// Le tunnel épouse le cadre pour dégager les deux voies même en coop.
	vec2 p = (UV - vec2(0.5, 0.45)) * 2.0;
	float radius = length(p);
	float angle = atan(p.y, p.x + 0.00001) / TAU;
	float travel = progress * (2.0 - progress);
	float strength = 1.0 - smoothstep(0.30, 0.95, progress);
	float edge = smoothstep(0.32, 1.08, radius);
	// Les trois rubans reprennent la spirale de l’icône du warp.
	float wheel = 3.0 * fract(angle - 0.13 * radius + 0.32 * travel);
	vec3 tint = wheel < 1.0 ? vec3(0.55, 0.46, 1.0)
		: (wheel < 2.0 ? vec3(1.0, 0.36, 0.76) : vec3(0.37, 0.92, 1.0));
	float arc = smoothstep(0.0, 0.55, fract(wheel)) * (1.0 - smoothstep(0.85, 1.0, fract(wheel)));
	float rim = abs(radius - (0.50 + 1.26 * travel - 0.12 * arc));
	float ring = (1.0 - smoothstep(0.0, 0.021, rim)) + 0.45 * (1.0 - smoothstep(0.0, 0.12, rim));
	// Des traits filent vers le joueur à différentes profondeurs.
	float lane = angle * 96.0;
	float seed = fract(sin(floor(lane) * 67.23) * 437.53);
	float head = fract(seed + 2.2 * travel);
	float lengthwise = abs(radius - (0.34 + 1.6 * head));
	float width = abs(fract(lane) - 0.18 - 0.64 * seed);
	float ray = (1.0 - smoothstep(0.0, 0.30 + 0.23 * seed, lengthwise))
		* (1.0 - smoothstep(0.0, 0.045 + 0.15 * seed, width));
	ray *= smoothstep(0.0, 0.16, head) * (1.0 - smoothstep(0.83, 1.0, head));
	float glow = arc * (ring + edge * 0.12);
	vec3 ray_tint = mix(vec3(1.0, 0.42, 0.78), vec3(0.35, 0.89, 1.0), seed);
	ALPHA = strength * min(1.0, edge * 0.44 + 0.36 * (glow + ray * edge));
	ALBEDO = pigment_rgb(vec3(0.16, 0.07, 0.33)) * ALPHA
		+ strength * (pigment_rgb(tint) * glow + pigment_rgb(ray_tint) * ray * edge);
}
