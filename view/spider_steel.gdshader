shader_type spatial;
render_mode specular_schlick_ggx;

uniform float heat = 0.0;
uniform float overload = 0.0;
uniform float hit = 0.0;
uniform float flow = 0.0;
uniform float night = 1.0;
varying float axial;

void vertex() {
	axial = VERTEX.y;
}

void fragment() {
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), base));
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float moon = max(0.0, dot(NORMAL, normalize(vec3(-0.65, 0.90, 0.36))));
	vec3 light = base * (0.18 + 0.29 * moon) + vec3(0.17, 0.35, 0.54) * rim * (0.21 + moon);
	// La lumière renvoyée par le sable débouche les cuivres à contre-jour.
	light = mix(base * vec3(0.52, 0.41, 0.33) + 0.52 * light, light, night);
	float zone = UV.y;
	if (zone > 2.5) {
		light += base * (0.55 + heat * 0.78) + vec3(0.0, 0.48, 0.51) * rim;
	} else if (zone > 1.5) {
		// L'onde de charge parcourt les cinq bobines jusqu'à la bouche du canon.
		float wave = smoothstep(0.24, 1.0, cos(3.0 * axial - flow));
		light += base * (0.54 + heat * (1.3 + wave * 2.2));
		light += vec3(0.95, 0.66, 0.25) * heat * heat * wave;
	} else if (zone > 0.5) {
		light += base * (1.12 + 1.3 * heat) + vec3(1.0, 0.32, 0.065) * heat * 0.55;
	} else {
		light += vec3(1.0, 0.20, 0.035) * overload * (0.16 + 0.82 * rim);
	}
	ALBEDO = base;
	METALLIC = UV.x;
	ROUGHNESS = 0.63 - 0.6 * UV.x;
	EMISSION = light + vec3(1.0, 0.50, 0.16) * hit * (0.24 + 0.76 * rim)
		+ vec3(1.0, 0.76, 0.35) * overload * step(0.5, zone);
}
