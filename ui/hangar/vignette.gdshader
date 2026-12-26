shader_type canvas_item;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float corners = smoothstep(.5, 1.8, dot(p, p));
	COLOR = vec4(.048,.053,.18, corners * .45);
}
