shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

#include "res://view/paint_light.gdshaderinc"
#include "res://view/sea_caustics.gdshaderinc"

global uniform float scenery_wind_time;
uniform bool whale = false;
uniform bool rabbit = false;
uniform vec4 edge_color : source_color = vec4(0.0);
varying vec3 local_position;

global uniform float fixture_light;
global uniform vec4 sky_light_mix;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;

// En Grande ville, la rangée de bureaux éclairés se reflète sur le Papillon.
uniform float office_height = 0.0;
varying float office_glow;

varying float elevation;

void vertex() {
	elevation = VERTEX.y;
	vec3 local = VERTEX - MODEL_MATRIX[3].xyz;
	local_position = transpose(mat3(MODEL_MATRIX)) * local;
	float depth = dot(local, MODEL_MATRIX[2].xyz);
	office_glow = 1.0 - smoothstep(1.0, 10.0, length(vec2(depth, local.y - office_height)));
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	// Retrouver la facette après les déformations du squelette et de la route.
	vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
	// Le pelage est visible des deux côtés. Orienter la face vers la caméra.
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	vec3 coat = texture(albedo_texture, UV).rgb;
	ROUGHNESS = 1.0;
	ALBEDO = coat * 0.80;
	// Préserver le contour sombre à contre-jour et au clair de lune.
	float sky = (mat3(INV_VIEW_MATRIX) * NORMAL).y;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 fill = mix(vec3(0.60, 0.56, 0.57), vec3(0.39, 0.40, 0.53), fixture_light);
	EMISSION = coat * fill * (1.15 + sky * 0.32) + rim * fixture_light * vec3(0.075, 0.08, 0.14);
	if (office_height > 0.0) {
		EMISSION += coat * fixture_light * vec3(0.26, 0.22, 0.18);
	}
	// Chaque espèce active uniquement sa propre source secondaire.
	if (whale) {
		float under = 1.0 - smoothstep(-0.74, 0.34, sky);
		float pattern = sea_caustics(local_position.xz * 1.32 + local_position.y * vec2(0.25, 0.39), scenery_wind_time);
		vec3 lagoon = vec3(0.15, 0.97, 0.71);
		ALBEDO *= vec3(0.35, 0.72, 0.82);
		EMISSION = coat * vec3(0.105, 0.33, 0.41);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// Laisser apparaître le réseau de lumière sur les facettes claires.
		EMISSION *= vec3(0.56, 0.72, 0.78);
		ALBEDO *= vec3(0.64, 0.81, 0.93);
		pattern *= 1.48;
#endif
		EMISSION += reflected_energy(lagoon * under * (0.10 + 0.32 * coat.g + 0.29 * pattern));
		EMISSION += rim * reflected_energy(mix(vec3(0.06, 0.15, 0.28), lagoon * 0.40, under));
	} else if (rabbit) {
		float ear = smoothstep(27.0, 31.0, local_position.y);
		float facing = clamp((mat3(INV_VIEW_MATRIX) * NORMAL).x, 0.0, 1.0);
		vec3 rose = vec3(1.0, 0.45, 0.19);
		EMISSION += coat * vec3(0.23, 0.13, 0.18);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		EMISSION *= vec3(0.61, 0.55, 0.78);
		ALBEDO *= 0.73;
#endif
		EMISSION += reflected_energy(rose * (ear * (0.39 + 0.74 * rim) + rim * (0.14 + 0.52 * facing)));
	} else if (edge_color.a > 0.0) {
		EMISSION *= 0.82;
		EMISSION += edge_color.rgb * edge_color.a * (0.11 * coat + rim * (0.62 + 0.38 * sky));
	}

	shade_inhabitant(sky_light_mix.x, ALBEDO, EMISSION);
	// La rangée de bureaux reste une source de lumière locale sur les ailes.
	if (office_height > 0.0) {
		vec3 amber = vec3(1.0, 0.54, 0.24);
		EMISSION += amber * (coat + rim * 0.24) * office_glow * (0.17 + fixture_light * 0.57);
	}
	FOG = scenery_fog(VERTEX, elevation);
}
