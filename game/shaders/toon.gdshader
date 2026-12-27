shader_type spatial;
// Banded sunlight computed here instead of with a light node. This costs one pass
// on entry-level phones. Vertex color multiplies the shared atlas.
render_mode unshaded, cull_back;

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec3 sun_direction = vec3(-0.5, 0.74, 0.44);
uniform vec3 lit_tint : source_color = vec3(1.0);
uniform vec3 mid_tint : source_color = vec3(0.8);
uniform vec3 shade_tint : source_color = vec3(0.6);
uniform vec3 fog_color : source_color = vec3(1.0);
uniform float fog_start = 90.0;
uniform float fog_end = 280.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_normal;
varying float fog_amount;

void vertex() {
	world_normal = mat3(MODEL_MATRIX) * NORMAL;
	float distance_to_eye = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	fog_amount = 0.8 * clamp((distance_to_eye - fog_start) / (fog_end - fog_start), 0.0, 1.0);
}

void fragment() {
	float light = dot(normalize(world_normal), sun_direction);
	vec3 tint = mix(shade_tint, mid_tint, smoothstep(0.0, 0.03, light));
	tint = mix(tint, lit_tint, smoothstep(0.42, 0.45, light));
	vec3 color = COLOR.rgb * texture(atlas, UV).rgb * tint;
	color += gloss * vec3(0.22, 0.18, 0.12) * smoothstep(0.93, 0.95, light);
	ALBEDO = mix(color, fog_color, fog_amount);
}
