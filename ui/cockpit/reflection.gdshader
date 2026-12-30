shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/lighting.gdshaderinc"
#include "res://ui/cockpit/body_shadow.gdshaderinc"
#include "res://ui/cockpit/interior_shadow.gdshaderinc"

varying vec3 interior;

// Distance entre deux marques au sol et courbure du tronçon derrière le bus.
// Le déplacement de la route s'arrête avec les animations réduites du garage.
uniform vec2 route;

void vertex() {
	vec3 position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	position.xy -= cabin_offsets.zw;
	projected = shadow_position(position);
	interior = interior_projection(position);
	daylight = direct_light();
}

// Une silhouette de conifères au pied des deux collines.
float pines(vec2 uv, float count) {
	float x = uv.x * count;
	float height = .09 + .12 * (.5 + .5 * sin(floor(x) * 11.7));
	return height * max(0.0, 1.0 - abs(fract(x) * 2.0 - 1.0));
}

vec3 landscape(vec2 uv) {
	float x = uv.x + route.y * .48;
	float y = uv.y;
	vec3 sky = mix(cabin_sky, vec3(.96, .81, .55), smoothstep(.0, .66, y));
	float far_edge = .35 + .075 * sin(x * 13.0) + .038 * sin(x * 28.0);
	float near_edge = .44 + .095 * sin(10.0 * x + 2.7) + .033 * cos(x * 21.0);
	vec3 scene = mix(sky, vec3(.22, .47, .55), smoothstep(-.008, .008, y - far_edge));
	scene = mix(scene, vec3(.11, .38, .32), smoothstep(-.008, .008, y - near_edge));
	float trees = max(pines(uv, 21.0), .76 * pines(uv, 32.0));
	float line = .59 - (.19 + trees) * smoothstep(.08, .42, abs(x - .5));
	scene = mix(scene, vec3(.025, .17, .15), smoothstep(-.01, .01, y - line));

	// Une chaussée à trois voies qui se resserre jusqu'au point de fuite.
	float depth = clamp((y - .56) / .44, .0, 1.0);
	float center = .5 - route.y * (1.0 - depth) * (1.0 - depth);
	float width = .023 + .42 * depth;
	float lane = abs(uv.x - center) / width;
	vec3 ground = mix(vec3(.48, .63, .12), vec3(.10, .36, .12), depth);
	vec3 asphalt = mix(vec3(.20, .21, .29), vec3(.055, .065, .095), depth);
	ground = mix(asphalt, ground, smoothstep(.96, 1.04, lane));
	float paint = 1.0 - smoothstep(.02, .055, abs(lane - .91));
	float dash = fract(.59 / (depth + .08) - route.x / 12.0);
	float broken = smoothstep(.0, .09, dash) * (1.0 - smoothstep(.46, .55, dash));
	paint += broken * (1.0 - smoothstep(.01, .045, abs(lane - .333)));
	ground = mix(ground, vec3(.98, .93, .76), paint * smoothstep(.03, .31, depth));
	return mix(scene, ground, smoothstep(.55, .57, y));
}

void fragment() {
	vec2 p = UV - .5;
	float shade = smoothstep(.10, .42, dot(p, p));
	float u = UV.x + p.y * .19 - cabin_direction.x * .065;
	float shine = (1.0 - smoothstep(.13, .14, u)) * (1.0 - UV.y);
	shine += smoothstep(.81, .82, u) * (1.0 - smoothstep(.88, .89, u));
	shine += .6 * smoothstep(.91, .915, u) * (1.0 - smoothstep(.93, .935, u));
	float sun = 1.0 - body_shadow();
	vec3 glass = landscape(UV) * (.20 + cabin_ambient * 1.35 + daylight * (.25 + sun * .16));
	glass += (cabin_sky * .32 + .04 * daylight) * shine + cabin_sky * .022;
	glass *= (1.0 - shade * .52) * (1.0 - .23 * interior_shadow(interior));
	ALBEDO = OUTPUT_IS_SRGB ? pow(glass, vec3(1.0 / 2.2)) : glass;
}
