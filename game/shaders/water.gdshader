shader_type spatial;
// Rain water on the streets. At the shore the surface goes under the street. The node is scaled up
// and down, so the mesh never changes, and the height of the surface is the depth of the water.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform vec3 murky : source_color = vec3(0.25, 0.31, 0.36);
uniform vec3 horizon : source_color = vec3(1.0);
uniform vec3 fog_color : source_color = vec3(1.0);
uniform float fog_start = 90.0;
uniform float fog_end = 280.0;
// The drops that fall on it.
uniform float rain = 0.0;

varying vec3 place;

void vertex() {
	// Close to zero, so the waves stay exact.
	place = vec3(VERTEX.x, (MODEL_MATRIX * vec4(VERTEX, 1.0)).y, VERTEX.z);
}

void fragment() {
	float away = length(VERTEX);
	// Low over the water one sees the sky in it, and from above the brown.
	float flat_view = 1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0);
	vec2 p = place.xz;
	float wave = sin(p.x * 0.9 + TIME * 1.1 + 1.6 * sin(p.y * 0.5)) * sin(p.y * 1.1 - TIME * 0.9 + 1.5 * sin(p.x * 0.6));
	vec3 color = mix(murky, horizon, 0.16 + 0.62 * smoothstep(0.55, 0.97, flat_view + 0.07 * wave));
	// Light on the crests, as thin lines.
	color += 0.12 * smoothstep(0.5, 0.56, wave) * (1.0 - smoothstep(0.66, 0.72, wave));
	if (rain > 0.0 && away < 45.0) {
		vec2 cell = floor(p * 1.1);
		float chance = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float turn = TIME * 1.3 + chance * 7.0;
		float age = fract(turn);
		// One drop in three, and other ones each time.
		float falls = step(0.66, fract(chance * 91.7 + floor(turn) * 0.37));
		float ring = abs(length(fract(p * 1.1) - 0.5) - age * 0.45);
		color += rain * falls * 0.3 * (1.0 - age) * (1.0 - smoothstep(0.015, 0.045, ring)) * (1.0 - away / 45.0);
	}
	float fog = 0.8 * clamp((away - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	ALBEDO = mix(color, fog_color, fog);
	ALPHA = 0.9 * smoothstep(0.0, 0.14, place.y);
}
