shader_type spatial;
render_mode cull_back, diffuse_burley;
// One leaf of the great tree (great_tree_leaves.gd): it follows its bough, then trembles on
// its own. The shadow pass moves the same way, so the spots of sun move on the ground.

uniform float gust = 1.3;
uniform vec3 through : source_color = vec3(0.25, 0.32, 0.08);   // light seen through the leaf
uniform float bough_size = 1.4;   // metres: leaves this close move together

varying flat vec3 tone;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float alone = hash(at) * TAU;
	float bough = hash(floor(at / bough_size)) * TAU;
	float loose = 0.4 + 0.6 * hash(at + 7.0);
	float t = TIME;
	// gusts cross the crown from one side to the other
	float puff = 0.45 + 0.55 * smoothstep(-0.4, 0.9, sin(t * 0.8 - at.x * 0.38 + at.z * 0.12 + sin(t * 0.31) * 2.0));
	vec3 sway = vec3(0.16 * sin(t * 1.15 + at.x * 0.2) + 0.10, 0.0, 0.08 * sin(t * 0.9 + at.z * 0.3));
	vec3 limb = vec3(sin(t * 2.1 + bough), 0.7 * sin(t * 2.7 + bough * 1.7), sin(t * 1.8 + bough * 2.3)) * 0.09;
	vec3 shake = vec3(sin(t * 7.0 + alone), sin(t * 8.3 + alone * 2.0), sin(t * 6.1 + alone * 3.0)) * 0.045 * loose;
	vec3 move = (sway + limb + shake) * puff * gust;
	float turn = (0.35 * sin(t * 5.0 + alone) * loose + 0.25) * puff * gust;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	VERTEX.xy = spin * VERTEX.xy;
	NORMAL.xy = spin * NORMAL.xy;
	// from the world to the leaf: its axes stay square, only their lengths differ
	mat3 axes = mat3(MODEL_MATRIX);
	VERTEX += move * axes / vec3(dot(axes[0], axes[0]), dot(axes[1], axes[1]), dot(axes[2], axes[2]));
	tone = COLOR.rgb;
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.8;
	BACKLIGHT = through;
}
