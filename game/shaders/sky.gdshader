shader_type spatial;
// Late-afternoon gradient on a dome that follows the camera.
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 horizon : source_color = vec3(1.0);
uniform vec3 middle : source_color = vec3(1.0);
uniform vec3 top : source_color = vec3(1.0);
uniform vec3 sun_direction = vec3(-0.5, 0.74, 0.44);
// At 1 the sun is a moon.
uniform float night = 0.0;
// At 1 the sun is behind the clouds.
uniform float clouds = 0.0;

varying vec3 direction;

void vertex() {
	direction = VERTEX;
}

void fragment() {
	vec3 d = normalize(direction);
	vec3 color = mix(horizon, middle, smoothstep(0.0, 0.16, d.y));
	color = mix(color, top, smoothstep(0.12, 0.6, d.y));
	float sun = dot(d, sun_direction);
	color = mix(color, mix(vec3(1.0, 0.82, 0.5), vec3(0.42, 0.36, 0.72), night), 0.6 * (1.0 - clouds) * smoothstep(0.955, 0.96, sun));
	ALBEDO = mix(color, mix(vec3(1.0, 0.95, 0.75), vec3(0.95, 0.93, 1.0), night), (1.0 - clouds) * smoothstep(0.985, 0.987, sun));
}
