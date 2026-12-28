shader_type canvas_item;
// Streets on the map screen. UV holds the direction and half width of the street in meters, so
// thin streets can stay visible when the whole city is on the screen.

uniform float zoom = 1.0;
uniform float thinnest = 1.0;

void vertex() {
	float size = length(UV);
	if (size > 0.0) {
		VERTEX += UV / size * max(size, thinnest / zoom);
	}
}
