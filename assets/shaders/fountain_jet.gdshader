shader_type spatial;
render_mode cull_back;
// The jets and splashes of a fountain (fountain_water.gd): cubes that fly, fall and stay on
// the voxel grid. No script moves them.
// COLOR: the speed they leave with (metres per second / SPEED_SCALE + 0.5), and the time of
// their flight (seconds / LIFE_SCALE). CUSTOM: phase, size, seed, spread.

const float SPEED_SCALE = 16.0;
const float LIFE_SCALE = 4.0;

uniform float voxel = 0.025;
uniform float gravity = 9.8;
uniform vec3 tones[3] : source_color;

varying flat vec3 tone;

float hash(float p) {
	return fract(sin(p * 127.1) * 43758.5453);
}

void vertex() {
	vec3 speed = (COLOR.rgb - 0.5) * SPEED_SCALE;
	float life = COLOR.a * LIFE_SCALE;
	float turn = TIME / life + INSTANCE_CUSTOM.x;
	float t = fract(turn) * life;
	float drop = mod(floor(turn), 1024.0) + INSTANCE_CUSTOM.z * 91.0;    // another drop at each turn
	vec3 spread = (vec3(hash(drop), hash(drop + 1.7), hash(drop + 3.1)) - 0.5) * INSTANCE_CUSTOM.w;
	vec3 at = (speed + spread) * t - vec3(0.0, 0.5 * gravity * t * t, 0.0);
	at = round(at / voxel) * voxel;
	tone = tones[int(hash(drop + 5.0) * 2.99)];
	VERTEX = VERTEX * INSTANCE_CUSTOM.y * mix(1.0, 0.55, t / life) + at;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	EMISSION = tone * 0.16;
}
