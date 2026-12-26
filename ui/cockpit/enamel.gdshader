shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/lighting.gdshaderinc"

#include "res://ui/cockpit/body_shadow.gdshaderinc"
#include "res://ui/cockpit/interior_shadow.gdshaderinc"

varying vec3 interior;

uniform bool roof_anchor = false;
uniform bool post = false;
uniform bool locked = false;
uniform float highlight = 0.0;
uniform float backlight = 0.0;
varying vec2 surface;

void vertex() {
	surface = VERTEX.xy;
	// Retirer le cadrage d’écran, en conservant le mouvement des pièces.
	// Les montants, étirés aux bords du cadre, ont pour origine celle du bus.
	vec3 position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	position.xy -= roof_anchor ? cabin_offsets.zw : cabin_offsets.xy;
	position = post ? VERTEX : position;
	projected = shadow_position(position);
	interior = interior_projection(position);
	daylight = direct_light();
}

void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 sun = cabin_direction;
	// Les UV Blender décrivent la planche entière, y compris sur les pièces
	// articulées. Le soleil entre par le pare-brise et les vitres latérales.
	vec2 p = (UV - 0.5) * vec2(16.7, -9.4);
	float bevel = 1.0 - clamp(n.z, 0.0, 1.0);
	float grain = fract(52.982 * fract(dot(floor(surface * 120.0), vec2(0.06711, 0.00584)))) - 0.5;
	float height = smoothstep(-4.9, -1.25, p.y);
	float side = p.x * sun.x + sun.y * p.y;
	float window = smoothstep(-3.2, 1.35, side + 1.1);
	float shade = 1.0 - body_shadow();
	float contact = 1.0 - .52 * interior_shadow(interior);
	float skyward = max(0.0, n.y);
	float diffuse = max(0.0, dot(n, sun));
	vec3 bounce = cabin_ambient * (1.59 + .58 * n.y + .12 * height);
	bounce += cabin_sky * (.055 + .28 * skyward);
	// À l’ombre des tôles il reste la lumière indirecte renvoyée par les vitrages.
	float bounce_sun = .20 + .22 * window + .09 * height;
	bounce += daylight * (.125 + .055 * height) * (1.0 - .65 * fixture_light);
	bounce += daylight * shade * bounce_sun;
	vec3 direct = daylight * shade * .57 * diffuse;
	vec3 light = bounce * contact + direct;
	// La sérigraphie et les cadrans prennent le relais à la tombée du jour.
	light += fixture_light * backlight * vec3(.235, .168, .12);
	if (!OUTPUT_IS_SRGB) {
		light *= .84;
	}
	vec3 paint = COLOR.rgb * light * (1.0 - .24 * bevel + .105 * grain);
	// La teinte du cuir reste perceptible du côté opposé au soleil.
	paint += cabin_ambient * .018;
	// Vernis : l’éclat parcourt les biseaux avec le cap du bus.
	vec3 halfway = normalize(sun + vec3(0.0, 0.0, 1.08));
	float gloss = pow(max(dot(n, halfway), 0.0), 25.0);
	float rim = pow(max(dot(n.xy, sun.xy), 0.0), 3.0);
	paint += daylight * shade * (gloss * (.012 + .58*bevel) + rim * .14);
	paint += cabin_sky * (.009 + skyward * skyward * .11) * contact;
	paint += highlight * (paint * .24 + vec3(.075, .047, .02));
	if (locked) {
		paint = vec3(dot(paint, vec3(.26, .61, .13))) * vec3(.65, .54, .7);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(paint, vec3(1.0 / 2.2)) : paint;
}
