shader_type spatial;
// Inverted hull: back faces pushed outward along smooth normals.
render_mode unshaded, cull_front;

uniform vec3 line_color : source_color = vec3(0.08, 0.03, 0.1);
uniform vec3 fog_color : source_color = vec3(1.0);
uniform float fog_start = 90.0;
uniform float fog_end = 280.0;
// World width at 1 m, and its limits. The upper limit must be more than a pixel at the distance
// where outlines end (CityMap.OUTLINE_VIEW), or far lines break up into dashes.
uniform float width = 0.0035;
uniform float min_width = 0.02;
uniform float max_width = 0.32;

varying float fog_amount;

void vertex() {
	float distance_to_eye = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * clamp(width * distance_to_eye, min_width, max_width);
	fog_amount = clamp((distance_to_eye - fog_start) / (fog_end - fog_start), 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(line_color, fog_color, fog_amount);
}
