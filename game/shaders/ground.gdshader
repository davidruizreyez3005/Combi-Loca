shader_type spatial;
// Large flat surfaces. Light is computed per corner because every face is flat;
// fog is computed per pixel because the triangles can be hundreds of meters long.
render_mode unshaded, cull_back;

uniform vec3 sun_direction = vec3(-0.5, 0.74, 0.44);
uniform vec3 lit_tint : source_color = vec3(1.0);
uniform vec3 mid_tint : source_color = vec3(0.8);
uniform vec3 shade_tint : source_color = vec3(0.6);
uniform vec3 fog_color : source_color = vec3(1.0);
uniform float fog_start = 90.0;
uniform float fog_end = 280.0;
// In the rain: darker, and puddles that show the sky.
uniform float wet = 0.0;

varying vec3 place;

void vertex() {
	float light = dot(normalize(mat3(MODEL_MATRIX) * NORMAL), sun_direction);
	vec3 tint = mix(shade_tint, mid_tint, step(0.0, light));
	COLOR.rgb *= mix(tint, lit_tint, step(0.43, light));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Only what lies flat gets puddles. This is negative on walls.
	place.y = NORMAL.y - 0.9;
}

void fragment() {
	float fog = 0.8 * clamp((length(VERTEX) - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	vec3 color = COLOR.rgb;
	if (wet > 0.0 && place.y > 0.0) {
		vec2 p = place.xz;
		float shape = sin(p.x * 0.43 + 2.1 * sin(p.y * 0.19)) * sin(p.y * 0.37 + 1.8 * sin(p.x * 0.23));
		float puddle = smoothstep(0.5, 0.54, shape * (0.4 + 0.6 * wet));
		color = mix(color * (1.0 - 0.28 * wet), fog_color * 0.92, wet * (0.1 + 0.42 * puddle));
	}
	ALBEDO = mix(color, fog_color, fog);
}
