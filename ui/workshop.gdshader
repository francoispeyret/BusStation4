shader_type canvas_item;
render_mode unshaded;

uniform sampler2D zones : filter_linear, repeat_disable;
uniform vec3 channel = vec3(0.0);
uniform vec2 radius;

void fragment() {
	if (dot(channel, channel) > 0.0) {
		float inside = dot(texture(zones, UV).rgb, channel);
		float edge = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * (TAU / 12.0);
			vec2 delta = radius * vec2(cos(angle), sin(angle));
			edge = max(edge, dot(texture(zones, UV + delta).rgb, channel));
		}
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), clamp(edge - inside, 0.0, 1.0));
	}
}
