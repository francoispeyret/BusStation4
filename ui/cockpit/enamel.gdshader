shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

#include "res://ui/cockpit/lighting.gdshaderinc"

uniform bool locked = false;
uniform float highlight = 0.0;
uniform float backlight = 0.0;
uniform bool under_wheel = false;
uniform bool paper = false;
varying vec2 surface;

void vertex() {
	surface = VERTEX.xy;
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
	// Ombres douces du montant ensoleillé et du pavillon sur le cuir.
	vec2 ray = p + sun.xy * (2.25 + 1.45 * height);
	float post = smoothstep(.08, .65, abs(abs(ray.x) - 7.92));
	float shade = mix(.23, 1.0, post) * (1.0 - .86 * smoothstep(4.9, 7.7, ray.y));
	float contact = 1.0;
	if (under_wheel) {
		vec2 rim = p - vec2(-3.42, -4.01) + sun.xy * .46;
		contact -= .57 * (1.0 - smoothstep(.22, .62, abs(length(rim) - 2.83)));
		contact *= .52 + .48 * smoothstep(.88, 1.34, length(rim));
	}
	if (paper) {
		contact *= .56 + .44 * smoothstep(.0, .40, 3.67 - p.y - (p.x+4.07)*.042);
	}
	float skyward = max(0.0, n.y);
	float diffuse = max(0.0, dot(n, sun));
	vec3 bounce = cabin_ambient * (1.28 + .58 * n.y + .12 * height);
	bounce += cabin_sky * (.055 + .28 * skyward);
	float bounce_sun = .068 + .20 * window + .13 * height;
	vec3 direct = daylight * shade * (bounce_sun + .57 * diffuse);
	vec3 light = contact * (bounce + direct);
	// La sérigraphie et les cadrans prennent le relais à la tombée du jour.
	light += fixture_light * backlight * vec3(.32, .24, .17);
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
	paint += daylight * shade * contact * (gloss * (.012 + .58*bevel) + rim * .14);
	paint += cabin_sky * (.009 + skyward * skyward * .11) * contact;
	paint += highlight * (paint * .24 + vec3(.075, .047, .02));
	if (locked) {
		paint = vec3(dot(paint, vec3(.26, .61, .13))) * vec3(.65, .54, .7);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(paint, vec3(1.0 / 2.2)) : paint;
}
