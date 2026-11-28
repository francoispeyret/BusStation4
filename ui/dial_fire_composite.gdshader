shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float halo_strength = 0.075;
uniform vec2 root_fade = vec2(1.0, 1.01);

// Le viewport transparent fournit déjà un bord prémultiplié. La lumière diffuse
// sur quelques pixels autour de la silhouette, y compris autour des braises.
void fragment() {
	vec4 flame = texture(TEXTURE, UV);
	vec2 spacing = TEXTURE_PIXEL_SIZE * 4.5;
	float halo = texture(TEXTURE, UV + vec2(spacing.x, 0.0)).a;
	halo += texture(TEXTURE, UV - vec2(spacing.x, 0.0)).a;
	halo += texture(TEXTURE, UV + vec2(0.0, spacing.y)).a;
	halo += texture(TEXTURE, UV - vec2(0.0, spacing.y)).a;
	halo *= halo_strength * (1.0 - flame.a);
	float alpha = opacity * (1.0 - smoothstep(root_fade.x, root_fade.y, UV.y));
	COLOR = vec4(flame.rgb + halo * vec3(1.0, 0.40, 0.09), flame.a + halo * 0.80) * alpha;
}
