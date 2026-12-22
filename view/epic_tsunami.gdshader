shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_always;

#include "res://view/biomes/course_projection.gdshaderinc"
#include "res://view/paint_light.gdshaderinc"

uniform sampler2D bubbles : repeat_enable, filter_linear_mipmap;
uniform float age;
uniform float power;
uniform float amplitude;
varying vec3 wave;

#include "res://view/epic_tsunami.gdshaderinc"

void vertex() {
	float lateral = UV.x * 2.0 - 1.0;
	VERTEX = tsunami_position(lateral, UV.y, age, amplitude);
	wave = vec3(lateral, UV.y, VERTEX.y);
	VERTEX *= power;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= course_drop(world, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	vec2 flow = wave.xy * vec2(0.78, 0.84) - age * vec2(0.08, 0.27);
	float billow = texture(bubbles, flow).r;
	float grit = texture(bubbles, flow * vec2(3.0, 2.8) + vec2(billow * 0.1, age * 0.18)).r;
	float spray = billow * 0.6 + grit * 0.4;
	float u = abs(wave.x);
	// La mousse se fragmente en fins filets au sommet du rouleau.
	float lace = texture(bubbles, flow * vec2(6.6, 3.8) + vec2(grit, spray) * 0.09).r;
	float froth_line = u + (spray - 0.5) * 0.50 + (lace - 0.5) * 0.25;
	float white = smoothstep(0.82, 0.90, froth_line);
	white += 0.58 * (1.0 - smoothstep(0.012, 0.038, abs(froth_line - 0.78)));
	vec2 current = vec2(wave.x * 1.5, wave.y * 0.17) - vec2(0.13, 0.15) * age;
	float streak = texture(bubbles, current + 0.016 * billow).r;
	float eddy = smoothstep(0.59, 0.83, streak + 0.14 * grit);
	float wash = smoothstep(0.46, 0.94, wave.y) + 1.0 - smoothstep(0.0, 0.15, wave.y);
	white = max(white, smoothstep(0.88, 0.99, 0.50 * eddy + 0.52 * spray + wash * 0.4));
	vec3 depth = pigment_rgb(vec3(0.005, 0.08, 0.33));
	vec3 sea = pigment_rgb(vec3(0.0, 0.61, 0.95));
	vec3 turquoise = pigment_rgb(vec3(0.10, 0.99, 0.88));
	float ridge = 0.54 * u + 0.33 * billow + 0.19 * spray;
	vec3 color = mix(depth, sea, clamp(0.05 + 0.45 * eddy + 0.24 * streak + 0.27 * u, 0.0, 1.0));
	color = mix(color, turquoise, smoothstep(0.27, 0.85, ridge) * (0.65 + 0.4 * eddy));
	vec3 surface = cross(dFdx(VERTEX), dFdy(VERTEX));
	vec3 normal = surface / max(0.000001, length(surface));
	float border = 1.0 - abs(dot(VIEW, normal));
	float lightness = abs(dot(normal, vec3(0.2, 0.88, 0.37)));
	vec3 froth = mix(vec3(0.11, 0.60, 0.88), vec3(1.3), smoothstep(0.29, 0.69, spray + (lace - 0.5) * 0.5));
	color *= 0.48 + 0.42 * lightness + 0.48 * border;
	float gleam = smoothstep(0.70, 0.99, border) * smoothstep(0.48, 0.70, grit) * (1.0 - white);
	ALBEDO = mix(color, froth * (0.72 + 0.42 * lightness), white) + gleam * vec3(0.23, 0.64, 0.82);
	float limit = wave.y + (spray - 0.5) * 0.24 + 0.13 * u * u * smoothstep(0.52, 0.91, wave.y);
	float alpha = smoothstep(0.0, 0.13, limit) * (1.0 - smoothstep(0.5, 0.92, limit));
	float lip = 1.0 - smoothstep(0.93, 1.0, u + (spray - 0.5) * 0.095);
	float shallow = smoothstep(0.76, 2.4, wave.z + 0.36 * white);
	ALPHA = alpha * mix(lip * (0.53 + 0.38 * white), 1.0, shallow);
	if (ALPHA < 0.05) discard;
}
