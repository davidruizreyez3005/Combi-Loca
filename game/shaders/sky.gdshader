shader_type spatial;
// Late-afternoon gradient on a dome that follows the camera.
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 horizon : source_color = vec3(1.0);
uniform vec3 middle : source_color = vec3(1.0);
uniform vec3 top : source_color = vec3(1.0);
uniform vec3 sun_direction = vec3(-0.5, 0.74, 0.44);

varying vec3 direction;

void vertex() {
	direction = VERTEX;
}

void fragment() {
	vec3 d = normalize(direction);
	vec3 color = mix(horizon, middle, smoothstep(0.0, 0.16, d.y));
	color = mix(color, top, smoothstep(0.12, 0.6, d.y));
	float sun = dot(d, sun_direction);
	color = mix(color, vec3(1.0, 0.82, 0.5), 0.6 * smoothstep(0.955, 0.96, sun));
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.75), smoothstep(0.985, 0.987, sun));
}
