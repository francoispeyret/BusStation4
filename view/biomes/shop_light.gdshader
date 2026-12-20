shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

global uniform float fixture_light;
uniform vec4 tint : source_color;
uniform vec2 boulevard_fade;
varying vec2 patch_uv;
varying flat float gain;

void vertex() {
	// Le bord étroit du trapèze est tourné vers la vitrine.
	float reach = 0.5 * (1.0 - VERTEX.z);
	VERTEX.x *= mix(0.72, 1.0, reach);
	patch_uv = vec2(VERTEX.x, reach);
	float depth = abs(CAMERA_POSITION_WORLD.z - MODEL_MATRIX[3].z);
	gain = smoothstep(0.55, 0.86, fixture_light) * (1.0 - smoothstep(boulevard_fade.x, boulevard_fade.y, depth));
	VERTEX.xz *= step(0.001, gain);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y -= course_drop(world, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	float side = abs(patch_uv.x) / mix(0.72, 1.0, patch_uv.y);
	float falloff = smoothstep(0.0, 0.09, patch_uv.y) * (1.0 - smoothstep(0.41, 1.0, patch_uv.y));
	ALBEDO = tint.rgb * vec3(1.0, 0.79, 0.56);
	ALPHA = 0.59 * gain * falloff * (1.0 - smoothstep(0.89, 1.0, side));
}
