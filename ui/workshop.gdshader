shader_type canvas_item;
render_mode unshaded;

uniform sampler2D zones : filter_linear, repeat_disable;
uniform bool active = false;
uniform vec2 radius;

void fragment() {
	if (active) {
		float inside = texture(zones, UV).r;
		float edge = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * (TAU / 12.0);
			vec2 delta = radius * vec2(cos(angle), sin(angle));
			edge = max(edge, texture(zones, UV + delta).r);
		}
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), clamp(edge - inside, 0.0, 1.0));
	}
}
