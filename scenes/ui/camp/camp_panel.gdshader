shader_type canvas_item;
// The night of a menu panel, and its edge that breaks up into cubes towards the scene
// (camp_panel.gd). Everything is in pixels of the screen.

uniform vec2 area = vec2(2160.0, 1215.0);
uniform float width = 700.0;  // from its side of the screen to the edge, without the curve
uniform float curve = 130.0;  // CampKit.CURVE
uniform bool from_left = true;
uniform vec4 night : source_color;
uniform vec4 flame : source_color;

const float STEP = 24.0;
const float TEETH = 5.0;  // the longest row of cubes still held by the panel
const float REACH = 330.0;  // how far the loose cubes go
const float CROWD = 0.42;  // of the loose cubes, against the edge
const float EMBERS = 0.3;  // share of the cubes that glow
const float FIRE_HEIGHT = 0.62;

float dice(vec2 cell) {
	cell.y += from_left ? 0.0 : 100.0;  // the two sides are not alike
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Where the held cubes of a row end, along x.
float edge_of(float row) {
	float from_middle = 2.0 * (row + 0.5) * STEP / area.y - 1.0;
	float shift = curve * max(0.0, 1.0 - from_middle * from_middle);
	float edge = (from_left ? width : area.x - width) + floor(shift / STEP + 0.5) * STEP;
	float tooth = floor(pow(dice(vec2(row, 3.0)), 1.4) * (TEETH + 1.0)) * STEP;
	return from_left ? edge + tooth : edge - tooth;
}

void fragment() {
	vec2 at = UV * area;
	float row = floor(at.y / STEP);
	float outside = from_left ? at.x - edge_of(row) : edge_of(row) - at.x;
	float heat = clamp(1.0 - abs(at.y / area.y - FIRE_HEIGHT) * 1.3, 0.25, 1.0);
	COLOR = vec4(night.rgb, 0.0);
	if (outside < 0.0) {
		// The cube at the end of some rows glows, about to go.
		float glow = step(-STEP, outside) * step(1.0 - EMBERS, dice(vec2(row, 21.0))) * heat;
		COLOR = mix(night, vec4(flame.rgb, 1.0), glow);
	} else if (outside < REACH) {
		// Loose cubes: they leave the edge, one row faster than the next, and shrink.
		float drift = TIME * mix(6.0, 18.0, dice(vec2(row, 9.0)));
		vec2 cell = vec2(floor((outside - drift) / STEP), row);
		vec2 middle = vec2((cell.x + 0.5) * STEP + drift, (row + 0.5) * STEP);
		float left = clamp(1.0 - middle.x / REACH, 0.0, 1.0);
		float there = smoothstep(0.0, 0.08, CROWD * left * left - dice(cell));
		float side = STEP * mix(0.35, 0.95, left) * there;
		vec2 away = abs(vec2(outside, at.y) - middle);
		if (max(away.x, away.y) < side * 0.5) {
			float glow = step(1.0 - EMBERS, dice(cell + 17.0)) * heat;
			COLOR = mix(vec4(night.rgb, 1.0), vec4(flame.rgb, 1.0), glow);
		}
	}
}
