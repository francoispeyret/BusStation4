shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform float roughness = 0.85;
uniform float cutoff_height;

varying float pilot_height;

void vertex() {
	pilot_height = VERTEX.y;
}

void fragment() {
	// La coupe reste sous le plancher du cockpit pour masquer les pieds sous la soucoupe.
	if (pilot_height < cutoff_height) {
		discard;
	}
	ALBEDO = texture(albedo_texture, UV).rgb;
	ROUGHNESS = roughness;
}
