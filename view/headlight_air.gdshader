shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled, blend_add;

#include "res://view/paint_light.gdshaderinc"

uniform float intensity = 0.0;
varying vec3 local_point;
varying flat vec3 eye;

void vertex() {
	VERTEX.z -= 3.0;
	local_point = VERTEX;
	eye = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz);
}

void fragment() {
	// Distance entre le rayon de vue et l'axe du phare, limitée aux six premiers mètres.
	vec3 ray = normalize(local_point - eye);
	float t = -dot(eye.xy, ray.xy) / max(0.0001, dot(ray.xy, ray.xy));
	float along = clamp(-eye.z - t * ray.z, 0.0, 6.0);
	vec3 delta = vec3(0.0, 0.0, -along) - eye;
	float radial = length(cross(delta, ray)) / (0.25 + 0.15 * along);
	float veil = (1.0 - smoothstep(0.0, 1.0, radial)) * (1.0 - smoothstep(0.0, 6.0, along));
	float core = length(cross(eye, ray));
	float halo = exp(-4.7 * core);
	ALBEDO = pigment_rgb(vec3(1.0, 0.58, 0.19));
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	veil *= 0.58;
	halo *= 0.75;
#endif
	ALPHA = intensity * (0.26 * veil + 0.86 * halo);
}
