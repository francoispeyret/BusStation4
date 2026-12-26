shader_type canvas_item;
render_mode unshaded;

#include "res://ui/cockpit/body_depth.gdshaderinc"
// Le canevas 2D non HDR lit en sRGB la sortie du viewport Forward+.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
#define DECODE_DEPTH
#endif
#include "res://ui/cockpit/interior_shadow.gdshaderinc"

// Le texte et les boutons sont des contrôles Godot sur le papier en 3D.
// Retrouver la profondeur du papier sous chaque fragment pendant sa rotation.
uniform vec4 paper_plane;

void fragment() {
	vec2 p = SCREEN_UV * paper_plane.xy;
	vec3 position = vec3(p.x - .5 * paper_plane.x, 4.7 - p.y, paper_plane.z + paper_plane.w * p.y);
	float shade = interior_shadow(interior_projection(position));
	COLOR.rgb *= 1.0 - .20 * shade;
}
