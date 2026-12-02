uniform sampler2D oil_brush : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

vec3 painted_oil(vec3 base, vec2 face_uv) {
	int swatch = clamp(int(floor((face_uv.x + 0.25) * 0.5)), 0, 3);
	vec2 local_uv = face_uv - vec2(2.0 * float(swatch), 0.0);
	vec2 padded = mix(vec2(0.03515625), vec2(0.96484375), local_uv);
	vec2 atlas_uv = vec2((float(swatch) + padded.x) * 0.25, padded.y);
	vec4 brush = texture(oil_brush, atlas_uv);
	// La couche alpha estompe chaque touche au milieu de la facette.
	return base * (1.0 + 4.27 * (brush.r - 0.928) * brush.a);
}
