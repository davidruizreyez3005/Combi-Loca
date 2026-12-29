shader_type canvas_item;
// Streets of the minimap. UV holds the direction and half width of the street in meters, so a
// street never gets thinner than a line one can see. Outside of the round window there is nothing.

uniform float zoom = 1.0;
/** The middle of the round window, in the meters of the mesh. */
uniform vec2 middle = vec2(0.0);
/** The radius of the window in pixels. */
uniform float window = 100.0;
/** Half width in pixels that a line has at least, on top of its share. */
uniform float least = 0.45;

varying vec2 away;

void vertex() {
	float size = length(UV);
	if (size > 0.0) {
		// Alleys may get thinner than avenues.
		VERTEX += UV / size * max(size, (least + size * 0.17) / zoom);
	}
	away = (VERTEX - middle) * zoom;
}

void fragment() {
	COLOR.a *= clamp(window - length(away), 0.0, 1.0);
}
