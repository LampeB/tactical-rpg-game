shader_type spatial;
render_mode unshaded, cull_back;
// A flame made of voxels (voxel_flame.gd): each cube of a small grid lights up, changes tone
// or goes out a dozen times a second, like a voxel animation drawn by hand.
// UV: the cube from the axis of the flame (x, z); UV2: its height, a seed; all in metres.
// CUSTOM0: radius and height of the flame.

uniform float beat = 12.0;    // drawings per second
uniform float glow = 1.25;    // over 1: the places give it a halo
uniform vec3 tones[4] : source_color;

varying flat vec3 tone;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 cell = vec3(UV.x, UV2.x, UV.y);
	float radius = CUSTOM0.x;
	float seed = UV2.y + fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.71, 0.53))) * 10.0;
	float t = floor(TIME * beat + seed * 7.0) / beat;
	float h = cell.y / CUSTOM0.y;    // 0 at the foot, 1 at the tip
	vec2 lean = vec2(noise(vec3(h * 2.0 - t * 2.6, seed * 9.1, 0.0)),
		noise(vec3(h * 2.0 - t * 2.6, 5.0, seed * 7.7))) - 0.5;
	float r = length(cell.xz / radius - lean * h * 1.9);
	float belly = 0.62 + 0.5 * sin(min(h * 2.6, 1.57)) - pow(h, 1.4);
	float lick = noise(vec3(cell.x / radius * 2.64, h * 3.3 - t * 5.5, cell.z / radius * 2.64 + seed * 31.0)) - 0.5;
	float heat = belly - r + lick * (0.3 + 1.3 * h);
	int k = clamp(int(3.7 - 3.6 * h + heat * 1.2 + (hash(cell * 91.0 + floor(t * beat)) - 0.5) * 1.5), 0, 3);
	tone = tones[k] * (0.75 + 0.35 * float(k));
	if (heat <= 0.0 || IN_SHADOW_PASS) {
		VERTEX = vec3(0.0);    // out: the cube folds into a point; and a flame throws no shadow
	}
}

void fragment() {
	ALBEDO = tone * glow;
}
