shader_type spatial;
// Les maillages des bus utilisent des faces visibles des deux côtés.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
}
