shader_type canvas_item;

uniform float hinge;
uniform float center_y = 248.0;
uniform float angle = 0.0;
varying float muted;

void vertex() {
	// Rotation autour de la reliure et projection en perspective vers le lecteur.
	float x = VERTEX.x - hinge;
	float z = abs(x) * sin(angle);
	float zoom = 2200.0 / (2200.0 - z);
	VERTEX = vec2(hinge, center_y) + vec2(x * cos(angle), VERTEX.y - center_y) * zoom;
	muted = float(COLOR.a > 0.26 && COLOR.a < 0.30);
}

void fragment() {
	if (muted > 0.5) {
		COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	}
	COLOR.rgb *= 1.0 - sin(angle) * 0.22;
}
