shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;

uniform float amplitude = 1.0;
uniform bool water = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float edge = r + 0.017 * sin(a * 14.0) + 0.009 * cos(a * 29.0);
	float ring = 1.0 - smoothstep(0.0, 0.042, abs(edge - 0.78));
	float ripple = (1.0 - smoothstep(0.0, 0.021, abs(edge - 0.63))) * smoothstep(-0.2, 0.7, sin(5.0 * a));
	float haze = 1.0 - smoothstep(0.43, 0.91, edge);
	vec3 tint = water ? vec3(0.015, 0.41, 0.84) : vec3(1.0, 0.18, 0.028);
	vec3 rim = water ? vec3(0.51, 0.93, 1.0) : vec3(1.0, 0.68, 0.21);
	ALBEDO = mix(tint, rim, 0.77 * ring);
	ALPHA = amplitude * (0.25 * haze + 0.75 * ring + 0.48 * ripple);
}
