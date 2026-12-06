shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec4 scene_color = textureLod(screen_texture, SCREEN_UV, 0.0);
	// La courbe suit la luma Rec. 709 de l'image sRGB et préserve le noir.
	float luma = dot(scene_color.rgb, vec3(0.2126, 0.7152, 0.0722));
	float shadow_weight = smoothstep(0.015, 0.11, luma) * (1.0 - smoothstep(0.15, 0.43, luma));
	scene_color.b += 0.12 * shadow_weight * (1.0 - scene_color.b);
	COLOR = scene_color;
}
