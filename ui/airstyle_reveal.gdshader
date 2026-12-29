shader_type canvas_item;
render_mode unshaded;

uniform sampler2D masks : filter_linear, repeat_disable;
uniform vec2 grid;
uniform vec2 tile;
uniform float zoom;
uniform float reveal;
uniform float glint;

void fragment() {
	vec2 uv = (UV - 0.5) / max(0.001, zoom) + 0.5;
	// La distance au contour du pouvoir exclut l’étoile déjà imprimée sur l’icône.
	vec2 cell = clamp(uv, vec2(0.002), vec2(0.998));
	float mask = texture(masks, (tile + cell) / grid).r;
	float edge = clamp(fwidth(mask) * 0.55, 0.04, 0.19);
	float opacity = smoothstep(0.25 - edge, 0.25 + edge, mask);
	vec3 art = texture(TEXTURE, uv).rgb;
	vec3 ink = mix(vec3(0.055, 0.06, 0.17), art, smoothstep(0.52 - edge, 0.52 + edge, mask));
	float sweep = uv.x + 0.34 * uv.y - mix(-0.2, 1.54, glint);
	float shine = 0.88 * (1.0 - smoothstep(0.025, 0.115, abs(sweep)));
	shine += 0.46 * (1.0 - smoothstep(0.008, 0.03, abs(sweep - 0.14)));
	float inside = step(max(abs(UV.x - 0.5), abs(UV.y - 0.5)), zoom * 0.5);
	COLOR = vec4(mix(ink, vec3(1.0), shine) * reveal, opacity * inside);
}
