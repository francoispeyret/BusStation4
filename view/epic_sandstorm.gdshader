shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;

#include "res://view/paint_light.gdshaderinc"

uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
uniform float strength;
uniform float age;
uniform float radius;
varying vec3 wall;

void vertex() {
	float h = VERTEX.y * 0.5 + 0.5;
	vec2 radial = normalize(VERTEX.xz);
	float angle = atan(radial.y, radial.x);
	float gust = sin(3.0 * angle - age * 5.2 - h * 8.0) + 0.41 * sin(7.0 * angle - 12.0 * h + 4.1 * age);
	float rim = radius * (0.95 + 0.86 * h * h) + (0.19 + h * 0.41) * gust;
	VERTEX = vec3(radial.x * rim, 12.0 * h - 0.25, radial.y * rim);
	NORMAL = normalize(vec3(radial.x, -0.65 * h, radial.y));
	wall = vec3(radial, h);
}

void fragment() {
	float h = wall.z;
	// Étirer les veines de sable dans le sens de rotation des filets lumineux.
	vec2 flow = vec2(UV.x + age * 0.39, h - 0.23 * age);
	vec2 slant = vec2(flow.x, flow.x + flow.y * 1.65);
	float grain = texture(dust, slant).r;
	float cloud = texture(dust, vec2(flow.x + age * 0.19, slant.y * 2.0 + grain * 0.08)).r;
	float curl = 3.0 * atan(wall.y, wall.x) - h * 25.5 - age * 15.0;
	float band = 0.5 + 0.5 * cos(curl + 1.25 * (grain - 0.5));
	float sand = smoothstep(0.31, 0.92, (grain * 0.7 + cloud * 0.3) * 0.68 + band * 0.42);
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float edge = 1.0 - facing;
	// Le pan devant le bus reste très diaphane, le profil du vortex accroche la lumière.
	float back = 1.0 - smoothstep(-0.16, 0.46, wall.y);
	float sleeve = smoothstep(0.0, 0.09, h) * (1.0 - smoothstep(0.56, 1.0, h));
	float foot = exp(-12.0 * h);
	float streak = smoothstep(0.73, 1.0, band) * smoothstep(0.24, 0.75, cloud);
	vec3 clay = pigment_rgb(vec3(0.70, 0.21, 0.072));
	vec3 amber = pigment_rgb(vec3(1.0, 0.68, 0.24));
	ALBEDO = mix(clay, amber, 0.38 + 0.62 * grain) + vec3(1.1, 0.56, 0.10) * (streak + edge * 0.6);
	float dissolve = smoothstep(0.055, 0.35, facing + (cloud - 0.52) * 0.46);
	ALPHA = strength * dissolve * (sleeve * sand * (0.065 + 0.34 * back + 0.19 * edge) + 0.57 * foot * cloud);
}
