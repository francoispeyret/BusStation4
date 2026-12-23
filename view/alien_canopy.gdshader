shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool highlight = false;
uniform bool interior_face = false;
uniform vec3 profile_center;
uniform vec3 profile_radii;
uniform float gas_time = 0.0;

varying vec3 canopy_position;
varying vec3 glass_normal;
varying flat vec2 lens_center;
varying flat float lens_width;

float scene_view_depth(vec2 uv, mat4 inverse_projection) {
	vec3 ndc = vec3(uv * 2.0 - 1.0, texture(scene_depth, uv).r);
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		ndc.z = ndc.z * 2.0 - 1.0;
	#endif
	vec4 view_position = inverse_projection * vec4(ndc, 1.0);
	return -view_position.z / max(view_position.w, 0.000001);
}

void vertex() {
	vec3 radial = VERTEX - profile_center;
	canopy_position = radial;
	vec3 smooth_normal = radial / (profile_radii * profile_radii);
	glass_normal = MODELVIEW_NORMAL_MATRIX * smooth_normal;
	vec4 center = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(profile_center + vec3(0.0, 0.40 * profile_radii.y, 0.0), 1.0);
	lens_center = 0.5 + 0.5 * center.xy / max(center.w, 0.001);
	lens_width = PROJECTION_MATRIX[0][0] * profile_radii.x / max(center.w, 0.001);
}

void fragment() {
	vec3 normal = normalize(glass_normal);
	vec3 eye = normalize(VIEW);
	float facing = abs(dot(normal, eye));
	float rim = pow(1.0 - clamp(facing, 0.0, 1.0), 2.8);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-eye, normal);
	float band_distance = (reflected.y - 0.24) * 4.4;
	float sky_band = exp(-band_distance * band_distance);
	float glint = pow(max(dot(reflected, normalize(vec3(-0.49, 0.60, 0.63))), 0.0), 24.0);
	vec3 sheen = mix(vec3(0.035, 0.55, 0.75), vec3(0.75, 0.93, 1.0), min(glint + 0.24 * rim, 1.0));

	if (highlight) {
		// Les éclats ne doivent pas passer devant le visage en vue oblique.
		ALBEDO = vec3(0.74, 0.96, 1.0);
		float side = abs(SCREEN_UV.x - lens_center.x) / lens_width;
		ALPHA = 0.80 * smoothstep(0.11, 0.25, side);
	} else if (interior_face) {
		// La surface intérieure suit sa propre courbure derrière le pilote.
		float arc_distance = (reflected.y - 0.40 + 0.22 * reflected.x) * 11.0;
		float sky_arc = exp(-arc_distance * arc_distance) * smoothstep(-0.82, 0.60, reflected.z);
		ALBEDO = mix(sheen, vec3(0.70, 0.90, 1.0), max(sky_arc, 0.58 * rim));
		ALPHA = min(0.84, 0.67 + 0.13 * sky_band + 0.20 * glint + 0.40 * rim + 0.42 * sky_arc);
	} else {
		vec3 p = canopy_position;
		float drift = gas_time * 0.64;
		vec2 gas = vec2(
			sin(2.5 * p.y + 1.4 * p.x - drift) + 0.32 * sin(2.1 * p.z - 1.5 * p.y + drift),
			cos(2.2 * p.x - 1.7 * p.z + 0.8 * drift) + 0.28 * sin(2.0 * p.y + p.x - drift)
		);
		float distance_fade = 1.0 - smoothstep(25.0, 70.0, length(VERTEX));
		float coverage = smoothstep(0.12, 0.52, facing);
		// La vitre ramène l'échantillon vers le centre surtout dans sa couronne extérieure.
		float radial = sqrt(max(0.0, 1.0 - facing * facing));
		vec2 to_center = lens_center - SCREEN_UV;
		vec2 radial_pixels = to_center * VIEWPORT_SIZE;
		vec2 radial_direction = radial_pixels / max(length(radial_pixels), 1.0);
		float lateral = abs(radial_direction.x);
		float loupe = smoothstep(0.60, 0.96, radial) * smoothstep(0.02, 0.17, facing);
		loupe *= mix(0.08, 1.0, smoothstep(0.30, 0.67, lateral));
		vec2 lens_shift = to_center * (0.14 * loupe);
		vec2 gas_shift = (0.85 * gas + 0.48 * normal.xy) * distance_fade * coverage / VIEWPORT_SIZE;
		vec2 dispersion = 0.16 * gas_shift;
		if (loupe > 0.0) {
			// La déformation forte porte sur le décor au-delà du cockpit.
			vec2 bent_uv = SCREEN_UV + lens_shift + gas_shift;
			vec2 margin = dispersion + 2.0 * radial_direction / VIEWPORT_SIZE;
			float direct_depth = scene_view_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
			float bent_depth = min(scene_view_depth(bent_uv + margin, INV_PROJECTION_MATRIX),
				scene_view_depth(bent_uv - margin, INV_PROJECTION_MATRIX));
			float clearance = min(direct_depth, bent_depth) + VERTEX.z;
			float scenery = smoothstep(6.8, 10.1, clearance);
			loupe *= scenery;
			lens_shift *= scenery;
		}
		vec2 shift = lens_shift + gas_shift;
		// Le décalage ne doit pas prélever un objet opaque situé devant la vitre.
		if (texture(scene_depth, SCREEN_UV + shift + dispersion).r > FRAGCOORD.z + 0.000002) {
			shift = vec2(0.0);
			dispersion = vec2(0.0);
		}
		vec3 dispersed = vec3(
			texture(scene_color, SCREEN_UV + shift + dispersion).r,
			texture(scene_color, SCREEN_UV + shift).g,
			texture(scene_color, SCREEN_UV + shift - dispersion).b
		);
		vec3 transmitted = dispersed * mix(vec3(0.92, 0.97, 1.0), vec3(0.69, 0.85, 0.96), rim);
		ALBEDO = mix(transmitted, sheen, 0.085 + 0.60 * rim + 0.10 * glint);
		ALPHA = mix(0.27 + 0.18 * coverage, 0.86, loupe);
	}
}
