shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
// The water of a basin, in voxel columns (fountain_water.gd): they rise and sink by half
// cubes, rings run out from where the jets fall and the foam gathers there. The top of each
// column is a small facet, which mirrors the square through the reflection probe.
// CUSTOM: the column from the axis of the fountain (x, z), in metres.

const int MAX_HITS = 24;

uniform float voxel = 0.04;
uniform float beat = 14.0;             // drawings per second
uniform vec4 hits[MAX_HITS];           // where water falls in: x, z, strength, phase
uniform int hit_count = 0;
uniform vec3 deep : source_color;
uniform vec3 clear : source_color;
uniform vec3 foam_color : source_color;

varying flat vec3 tone;
varying flat float foam;
varying flat vec2 lean;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float wave(vec2 c, float t) {
	float h = 0.22 * sin(c.x * 3.1 + t * 1.9) + 0.22 * sin(c.y * 3.7 - t * 1.5 + c.x)
		+ 0.15 * sin((c.x + c.y) * 6.0 + t * 2.7);
	for (int i = 0; i < hit_count; i++) {
		float d = distance(c, hits[i].xy);
		h += hits[i].z * sin(d * 19.0 - t * 10.0 + hits[i].w) * exp(-d * 2.8) * 1.4;
	}
	return h;
}

void vertex() {
	vec2 c = INSTANCE_CUSTOM.xy;
	float t = floor(TIME * beat) / beat;
	float h = wave(c, t);
	lean = clamp(h - vec2(wave(c + vec2(voxel, 0.0), t), wave(c + vec2(0.0, voxel), t)), -1.0, 1.0);
	float churn = 0.0;
	for (int i = 0; i < hit_count; i++) {
		churn += hits[i].z * smoothstep(0.24, 0.02, distance(c, hits[i].xy) + 0.17 * hash(c + floor(TIME * 9.0)));
	}
	foam = churn > 0.38 ? 1.0 : 0.0;
	tone = foam > 0.5 ? foam_color : mix(deep, clear, clamp(h * 0.6 + 0.4 + 0.25 * hash(c + 3.0), 0.0, 1.0));
	VERTEX.y += round(h * 1.4) * 0.25 * voxel;
}

void fragment() {
	vec3 side = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (side.y > 0.7) {
		NORMAL = normalize((VIEW_MATRIX * vec4(lean.x * 0.13, 1.0, lean.y * 0.13, 0.0)).xyz);
	}
	ALBEDO = tone;
	ROUGHNESS = foam > 0.5 ? 0.9 : 0.02;
	SPECULAR = foam > 0.5 ? 0.3 : 1.0;
	METALLIC = foam > 0.5 ? 0.0 : 0.6;
}
