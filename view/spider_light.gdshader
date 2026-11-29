shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform bool fire = false;
uniform float strength = 1.0;

varying vec3 source_position;

void vertex() {
	source_position = VERTEX;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	if (fire) {
		float texture_band = 0.5 + 0.5 * sin(dot(source_position, vec3(21.0, 26.0, 17.0)));
		float flame_body = smoothstep(0.12, 0.85, facing);
		ALBEDO = mix(COLOR.rgb * (0.82 + 0.17 * texture_band),
			vec3(1.0, 0.96, 0.72), flame_body * 0.6);
		ALPHA = (0.74 + 0.22 * flame_body) * smoothstep(0.01, 0.30, facing) * strength;
	} else {
		float outlet = source_position.y + 0.5;
		float taper = smoothstep(0.0, 0.13, outlet) * (1.0 - 0.22 * smoothstep(0.68, 1.0, outlet));
		ALBEDO = mix(vec3(1.0, 0.03, 0.025), vec3(1.0, 0.12, 0.08), outlet);
		ALPHA = (0.22 + 0.78 * pow(facing, 0.65)) * taper * strength;
	}
}
