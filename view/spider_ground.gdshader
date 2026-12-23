shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// INSTANCE_CUSTOM is used for batches of ground marks. Single decals use decal.
uniform bool instanced = false;
uniform vec4 decal = vec4(0.0);
varying vec4 pattern;

float hash(vec2 p) {
	vec3 n = fract(vec3(p.xyx) * 0.1031);
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1)), f.x), f.y);
}

void vertex() {
	pattern = instanced ? INSTANCE_CUSTOM : decal;
}

void fragment() {
	vec2 p = 2.0 * UV - 1.0;
	float radius = length(p);
	float mode = pattern.r;
	float heat = pattern.g;
	float seed = pattern.b;
	float strength = pattern.a;
	vec3 paint = vec3(0.0);
	float opacity = 0.0;
	if (mode < 1.5) {
		// Soot and cooling fragments in the grooves in the asphalt.
		float rough = noise_2d(p * 6.2 + seed * 9.0);
		float grain = noise_2d(p * 37.0 + seed * 11.0);
		float rim = radius + rough * 0.25;
		float charred = 1.0 - smoothstep(0.55, 1.07, rim);
		float core = charred * (0.21 + grain * 0.79);
		float ember = (1.0 - smoothstep(0.10, 0.88, radius)) * smoothstep(0.48, 0.95, grain) * heat;
		paint = mix(mix(vec3(0.042, 0.030, 0.026), vec3(0.17, 0.10, 0.073), rough),
			vec3(1.0, 0.24, 0.045), ember);
		opacity = charred * (0.59 + 0.38 * core);
	} else if (mode < 2.5 || mode > 4.5) {
		// Two-lane blast footprint, with a continuous border and aiming reticle.
		vec2 ap = abs(p);
		float frame = max(ap.x, ap.y);
		float mask = 1.0 - smoothstep(0.975, 1.0, frame);
		float outline = smoothstep(0.91, 0.96, frame);
		float stripe = smoothstep(0.35, 0.64, cos((p.y + p.x) * 30.0));
		float rim_stripe = stripe * smoothstep(0.82, 0.91, frame);
		float ring = 1.0 - smoothstep(0.020, 0.045, abs(radius - 0.37));
		float crosshair = (1.0 - smoothstep(0.012, 0.035, min(ap.x, ap.y))) * (1.0 - step(0.19, radius));
		float highlight = max(max(outline, rim_stripe), max(ring, crosshair));
		if (mode > 4.5) {
			// Le cercle se ferme sur l'impact, tout en gardant la zone de dégâts fixe.
			float countdown = abs(radius - mix(0.92, 0.37, heat));
			float sectors = smoothstep(0.04, 0.08, min(ap.x, ap.y));
			highlight = max(highlight, sectors * (1.0 - smoothstep(0.012, 0.032, countdown)));
		}
		paint = mix(vec3(0.85, 0.042, 0.025), vec3(1.0, 0.54 + 0.24 * heat, 0.24), highlight);
		opacity = mask * (0.25 + heat * 0.18 + highlight * 0.48);
	} else if (mode < 3.5) {
		// Pool of light at each scanning eye's focal point.
		float pool = 1.0 - smoothstep(0.0, 1.0, radius);
		paint = mix(vec3(1.0, 0.025, 0.015), vec3(1.0, 0.30, 0.12), pool);
		opacity = pool * 0.39;
	} else {
		// Expanding front of an explosion.
		float ring = 1.0 - smoothstep(0.045, 0.22, abs(radius - 0.74));
		paint = mix(vec3(1.0, 0.13, 0.025), vec3(1.0, 0.85, 0.53), ring);
		opacity = ring;
	}
	ALBEDO = paint;
	ALPHA = opacity * strength;
}
