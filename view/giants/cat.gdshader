shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;

#include "res://view/biomes/course_projection.gdshaderinc"

#include "res://view/paint_light.gdshaderinc"
#include "res://view/sea_caustics.gdshaderinc"

global uniform float scenery_wind_time;
global uniform float course_paint_scroll;
uniform bool whale = false;
uniform float water_height = 0.0;
uniform bool rabbit = false;
uniform vec4 edge_color : source_color = vec4(0.0);
varying vec3 world_position;
varying float local_height;

global uniform float fixture_light;
global uniform vec4 sky_light_mix;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;

// En Grande ville, la rangée de bureaux éclairés se reflète sur le Papillon.
uniform float office_height = 0.0;
varying float office_glow;


void vertex() {
	world_position = VERTEX;
	vec3 local = VERTEX - MODEL_MATRIX[3].xyz;
	local_height = dot(local, MODEL_MATRIX[1].xyz);
	float depth = dot(local, MODEL_MATRIX[2].xyz);
	office_glow = 1.0 - smoothstep(1.0, 10.0, length(vec2(depth, local.y - office_height)));
	VERTEX.y -= course_drop(VERTEX, MAIN_CAM_INV_VIEW_MATRIX);
}

void fragment() {
	// La Baleine reçoit la lumière de la mer avant la courbure visuelle de la route.
	vec3 surface = whale ? mat3(VIEW_MATRIX) * world_position : VERTEX;
	vec3 face = cross(dFdx(surface), dFdy(surface));
	// Le pelage est visible des deux côtés. Orienter la face vers la caméra.
	if (dot(face, face) > 0.0) {
		NORMAL = normalize(dot(face, VIEW) < 0.0 ? -face : face);
	}
	vec3 coat = texture(albedo_texture, UV).rgb;
	ROUGHNESS = 1.0;
	ALBEDO = coat * 0.80;
	// Préserver le contour sombre à contre-jour et au clair de lune.
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float sky = world_normal.y;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 fill = mix(vec3(0.60, 0.56, 0.57), vec3(0.39, 0.40, 0.53), fixture_light);
	EMISSION = coat * fill * (1.15 + sky * 0.32) + rim * fixture_light * vec3(0.075, 0.08, 0.14);
	if (office_height > 0.0) {
		EMISSION += coat * fixture_light * vec3(0.26, 0.22, 0.18);
	}
	// Chaque espèce active uniquement sa propre source secondaire.
	if (whale) {
		// Projeter la facette sur l’eau le long du rayon, dans le repère du Pont.
		vec3 to_water = vec3(0.14, -1.0, 0.12);
		float height = max(world_position.y - water_height, 0.0);
		vec2 water = world_position.xz - vec2(0.0, course_paint_scroll);
		water += height * to_water.xz;
		float facing = dot(world_normal, normalize(to_water));
		float under = smoothstep(-0.08, 0.80, facing) / (1.0 + 0.007 * height);
		float pattern = sea_caustics(water * 1.37, scenery_wind_time);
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
		float ear = smoothstep(27.0, 31.0, local_height);
		float facing = clamp(world_normal.x, 0.0, 1.0);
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
	FOG = course_fog(VERTEX);
}
