shader_type canvas_item;
// A sheet of night cut in cubes that burn away from `center`.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.6, 0.6);
uniform vec2 area = vec2(1920.0, 1080.0);
uniform vec3 night : source_color = vec3(0.04, 0.05, 0.08);
uniform vec3 fire : source_color = vec3(1.0, 0.55, 0.23);
uniform float cube = 40.0;

const float EDGE = 0.09;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * area / cube);
	vec2 at = (cell + 0.5) * cube / area;
	vec2 aspect = vec2(area.x / area.y, 1.0);
	float when = distance(at * aspect, center * aspect) / 1.5 * 0.75 + random(cell) * 0.25;
	float burnt = progress * 1.15 - when;
	if (burnt > EDGE) {
		discard;
	}
	COLOR = burnt > 0.0 ? vec4(fire, 1.0 - burnt / EDGE * 0.7) : vec4(night, 1.0);
}
