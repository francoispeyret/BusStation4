shader_type canvas_item;
render_mode unshaded;

uniform sampler2D zones : filter_linear, repeat_disable;
uniform vec2 pointer = vec2(-1.0);
uniform vec3 channel = vec3(0.0);
uniform vec2 radius;

void fragment() {
	// Un canal du masque par poste. Aucune lecture de texture vers le processeur.
	vec3 selected = channel;
	if (dot(selected, selected) == 0.0 && pointer.x >= 0.0) {
		selected = step(vec3(0.5), texture(zones, pointer).rgb);
	}
	if (dot(selected, selected) > 0.0) {
		float inside = dot(texture(zones, UV).rgb, selected);
		float edge = 0.0;
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * (TAU / 12.0);
			vec2 delta = radius * vec2(cos(angle), sin(angle));
			edge = max(edge, dot(texture(zones, UV + delta).rgb, selected));
		}
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), clamp(edge - inside, 0.0, 1.0));
	}
}
