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

void vertex() {
	float light = dot(normalize(mat3(MODEL_MATRIX) * NORMAL), sun_direction);
	vec3 tint = mix(shade_tint, mid_tint, step(0.0, light));
	COLOR.rgb *= mix(tint, lit_tint, step(0.43, light));
}

void fragment() {
	float fog = 0.8 * clamp((length(VERTEX) - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	ALBEDO = mix(COLOR.rgb, fog_color, fog);
}
