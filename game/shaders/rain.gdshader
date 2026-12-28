shader_type spatial;
// Drops of rain around the camera. The mesh has only a place in a box for each drop. The box repeats
// through the world, so driving fast goes through the rain and does not carry it along.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, world_vertex_coords;

uniform float amount = 0.0;
uniform vec3 color : source_color = vec3(0.86, 0.91, 1.0);
// How fast the camera moves, in m/s.
uniform vec3 travel = vec3(0.0);
const vec3 BOX = vec3(26.0, 15.0, 26.0);
const float FALL = 21.0;

varying float seen;

void vertex() {
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 middle = CAMERA_POSITION_WORLD + vec3(ahead.x, 0.0, ahead.z) * 9.0;
	vec3 at = VERTEX * BOX;
	at.y -= mod(TIME * FALL, BOX.y);
	at = mod(at - middle, BOX) - BOX * 0.5 + middle;
	vec3 way = normalize(vec3(1.5, -FALL, 0.8) - travel * 0.55);
	vec3 to_eye = at - CAMERA_POSITION_WORLD;
	float away = length(to_eye);
	vec3 side = normalize(cross(way, to_eye));
	seen = step(CUSTOM0.x, amount) * smoothstep(1.2, 3.0, away);
	VERTEX = at + way * (UV.y - 0.5) * 1.05 + side * (UV.x - 0.5) * (0.014 + 0.0019 * away);
}

void fragment() {
	ALBEDO = color;
	ALPHA = 0.55 * seen;
}
