// What makes a loose piece of a character bend (hair, crest, cape, skirt): see
// scripts/utils/loose_pieces.gd. UV2 places each voxel in a cage of points, and `cage` says
// how far each point has moved. Then no vertex may enter the body: its parts are distance
// fields, all in one 3D texture. Included by voxel_surface.gdshaderinc when LOOSE is defined.

const int MAX_POINTS = 96;
const int MAX_WALLS = 10;

uniform vec3 cage_rest[MAX_POINTS];
uniform vec3 cage[MAX_POINTS];
uniform int columns = 2;
uniform int rows = 2;
uniform bool cloth = false;    // a sheet turns with its cage, and its light with it

uniform sampler3D body_field : filter_linear, repeat_disable;
uniform vec3 field_size = vec3(1.0);  // cells
uniform float field_cell = 0.015625;  // metres
uniform float field_reach = 0.08;     // metres at the ends of the bytes
uniform int walls = 0;
uniform mat4 wall_from[MAX_WALLS];    // from this piece to the part
uniform vec3 wall_rest[MAX_WALLS];    // the same at rest: a mere offset
uniform vec3 wall_low[MAX_WALLS];     // corner of its box, metres
uniform vec4 wall_box[MAX_WALLS];     // cells of its box, and the first layer in the texture
uniform float skin = 0.014;           // how far the outer layers are held off, at most

float wall_distance(int k, vec3 at) {
	vec3 cell = (at - wall_low[k]) / field_cell;
	if (any(lessThan(cell, vec3(0.5))) || any(greaterThan(cell, wall_box[k].xyz - 0.5))) return 1.0;
	cell.z += wall_box[k].w;
	return (textureLod(body_field, cell / field_size, 0.0).r * 2.0 - 1.0) * field_reach;
}

vec3 keep_out(vec3 at, vec3 from) {
	const float e = 0.008;
	for (int turn = 0; turn < 2; turn++) {
		for (int k = 0; k < walls; k++) {
			vec3 q = (wall_from[k] * vec4(at, 1.0)).xyz;
			float d = wall_distance(k, q);
			if (d > skin) continue;
			// the layers of a lock keep their order, and what is sewn in at rest stays in
			float d0 = wall_distance(k, from + wall_rest[k]);
			float need = min(d0, skin * d0 / (d0 + 0.02 + skin) + 0.004);
			if (d >= need) continue;
			vec3 out_way = vec3(
				wall_distance(k, q + vec3(e, 0, 0)) - wall_distance(k, q - vec3(e, 0, 0)),
				wall_distance(k, q + vec3(0, e, 0)) - wall_distance(k, q - vec3(0, e, 0)),
				wall_distance(k, q + vec3(0, 0, e)) - wall_distance(k, q - vec3(0, 0, e)));
			if (dot(out_way, out_way) < 1e-9) continue;
			at += transpose(mat3(wall_from[k])) * normalize(out_way) * (need - d);
		}
	}
	return at;
}

vec3 read_cage(vec2 g, bool rest) {
	g = clamp(g, vec2(0.0), vec2(float(columns - 1), float(rows - 1)));
	ivec2 a = min(ivec2(g), ivec2(columns - 2, rows - 2));
	vec2 f = g - vec2(a);
	int i = a.x * rows + a.y;
	if (rest) return mix(mix(cage_rest[i], cage_rest[i + 1], f.y), mix(cage_rest[i + rows], cage_rest[i + rows + 1], f.y), f.x);
	return mix(mix(cage[i], cage[i + 1], f.y), mix(cage[i + rows], cage[i + rows + 1], f.y), f.x);
}

void bend(inout vec3 vertex, inout vec3 normal, vec2 place) {
	vec2 g = place * vec2(float(columns - 1), float(rows - 1));
	if (cloth) {
		vec3 rest_u = read_cage(g + vec2(0.5, 0.0), true) - read_cage(g - vec2(0.5, 0.0), true);
		vec3 rest_v = read_cage(g + vec2(0.0, 0.5), true) - read_cage(g - vec2(0.0, 0.5), true);
		vec3 now_u = rest_u + read_cage(g + vec2(0.5, 0.0), false) - read_cage(g - vec2(0.5, 0.0), false);
		vec3 now_v = rest_v + read_cage(g + vec2(0.0, 0.5), false) - read_cage(g - vec2(0.0, 0.5), false);
		vec3 a = normalize(cross(rest_u, rest_v));
		vec3 b = normalize(cross(now_u, now_v));
		vec3 w = cross(a, b);
		float c = dot(a, b);
		if (c > -0.9) normal = normalize(normal + cross(w, normal) + cross(w, cross(w, normal)) / (1.0 + c));
	}
	vertex = keep_out(vertex + read_cage(g, false), vertex);
}
