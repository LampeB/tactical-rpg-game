shader_type spatial;
// Grain and seams of a voxel cloth or plate, without a texture.

uniform vec3 tint : source_color;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
varying vec3 at;

float random(vec3 p) {
	return fract(sin(dot(p, vec3(12.99, 78.23, 37.72))) * 43758.5);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 voxel = floor(at * 42.0 + 0.01);
	float seam = mod(voxel.y, 7.0) < 1.0 ? 0.72 : 1.0;
	ALBEDO = tint * (0.78 + 0.34 * random(voxel)) * seam;
	ROUGHNESS = mix(1.0, 0.45, metal);
	METALLIC = metal * 0.5;
}
