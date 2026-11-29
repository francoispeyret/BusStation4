shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 span;
uniform float radius = 1.0;
uniform vec4 tint : source_color = vec4(0.49, 0.67, 1.0, 1.0);
uniform float strength;
uniform float flow;
varying float along_beam;

void vertex() {
	along_beam = VERTEX.y + 0.5;
	VERTEX.xz *= radius;
	VERTEX.y = 0.0;
	VERTEX += span * along_beam;
}

void fragment() {
	float stream = fract(along_beam * 3.0 + flow);
	float band = smoothstep(0.38, 0.46, stream) * (1.0 - smoothstep(0.47, 0.56, stream));
	float streak = 0.5 + 0.5 * cos(TAU * (UV.x * 9.0 + 0.6 * along_beam));
	float cloud = 0.11 + 0.065 * streak + 0.22 * band;
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float boundary = 0.63 + 0.37 * edge;
	float core = smoothstep(0.72, 1.0, along_beam);
	ALBEDO = mix(tint.rgb, vec3(0.78, 1.0, 1.0), band * 0.56 + core * 0.24);
	ALPHA = cloud * boundary * strength * mix(0.78, 1.42, core);
}
