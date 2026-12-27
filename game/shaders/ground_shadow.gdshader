shader_type spatial;
// Flat cartoon shadow laid on the ground.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform vec3 shadow_color : source_color = vec3(0.16, 0.06, 0.24);
uniform float strength = 0.42;
// 0 = solid polygon, 1 = rounded blob that uses UV.
uniform float blob = 0.0;

void fragment() {
	vec2 edge = abs(UV * 2.0 - 1.0);
	float rounded = 1.0 - smoothstep(0.75, 1.0, length(max(edge - 0.45, 0.0)) / 0.55);
	float fog = clamp((length(VERTEX) - 90.0) / 190.0, 0.0, 1.0);
	ALBEDO = shadow_color;
	ALPHA = (1.0 - 0.8 * fog) * strength * mix(1.0, rounded, blob) * COLOR.a;
}
