shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D coat : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 aura : source_color;
uniform bool gallop = false;
uniform bool daylight_wings = false;
uniform bool golden_feathers = false;
uniform float stride = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
	if (gallop) {
		// Les quatre sabots du bélier de la prairie sont fixes dans son GLB.
		// Donner aux paires avant et arrière des appuis opposés autour de l'épaule.
		float phase = stride + step(0.0, local.x) * PI + 0.62 * sign(local.z);
		float hoof = 1.0 - smoothstep(0.0, 9.0, local.y);
		VERTEX.x += 3.2 * sin(phase) * hoof;
		VERTEX.y += 2.4 * max(0.0, cos(phase)) * hoof;
	}
}

void fragment() {
	vec3 surface = cross(dFdx(VERTEX), dFdy(VERTEX));
	if (dot(surface, surface) > 0.0) {
		NORMAL = normalize(dot(surface, VIEW) < 0.0 ? -surface : surface);
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 skin = texture(coat, UV).rgb;
	if (golden_feathers) {
		vec3 gold = mix(vec3(1.0, 0.21, 0.01), vec3(1.0, 0.86, 0.22), skin.g);
		skin = mix(skin, gold, smoothstep(0.08, 0.45, skin.g));
	}
	if (daylight_wings) {
		// Les ocelles irisés changent de teinte quand l'aile se relève.
		float pigment = 0.5 + 0.5 * sin(local.y * 0.85 + 2.6 * NORMAL.x);
		vec3 fleck = mix(aura.rgb, vec3(1.0, 0.055, 0.43), pigment);
		skin = fleck * (0.26 + 1.8 * skin) + skin * 0.42;
	}
	ROUGHNESS = 0.88;
	ALBEDO = skin * 0.90;
	EMISSION = skin * 0.28 + aura.rgb * (0.022 + 0.65 * rim);
}
