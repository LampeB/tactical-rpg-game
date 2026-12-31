// Voxel assets from VoxelGen: what each voxel *is* (its surface) drives its gloss, its
// metal, its grain and how it reacts to states (wet, dirty). The surface id is in the vertex
// colour alpha (id = round(COLOR.a * 255)); the values come from the palette
// (surfaces.json), set by voxel_surfaces.gd. States are per instance:
// node.set_instance_shader_parameter("wetness", 1.0).
// Shared by voxel_surface.gdshader and voxel_surface_fade.gdshader (a body that vanishes).
// The same files live in LampeB/voxelgen (godot/shaders) and in the game (assets/shaders).

const int MAX_SURFACES = 32;

uniform sampler2D albedo_tex : source_color, filter_nearest, hint_default_white;
uniform float surf_roughness[MAX_SURFACES];
uniform float surf_metallic[MAX_SURFACES];
uniform float surf_porous[MAX_SURFACES];   // 1 = soaks water (darkens), 0 = water beads on it
uniform int surf_grain[MAX_SURFACES];      // GRAIN_*
uniform bool grained = true;               // off without an atlas (kit, props): nothing gives the size of a voxel
uniform vec3 glow_color = vec3(0.0);       // linear; outline, hit flash...
uniform float glow_energy = 0.0;

const int GRAIN_BRUSHED = 1;   // metal: brushed along its length, each bit hammered a little askew
const int GRAIN_WOVEN = 2;     // cloth: a twill, faded in places
const int GRAIN_HIDE = 3;      // leather: worn, shinier patches
const int GRAIN_FIBRE = 4;     // wood, hair, plants: long strands
const int GRAIN_PITTED = 5;    // stone, rust, bone: rough specks
const float VOXELS = 128.0;    // per metre, on characters and what they carry

// states, per instance
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;      // rain: everything, tops more
instance uniform float wet_line = -1000.0;                         // world height under which it is soaked (puddle, river)
instance uniform float dirt : hint_range(0.0, 1.0) = 0.0;          // mud: from the ground up
instance uniform float dirt_height = 0.6;                          // metres above the object's origin

varying vec3 world_pos;
varying vec3 world_nrm;
varying vec3 local_pos;
varying vec3 part_pos;   // in the part's own space: the grain moves with it
varying flat int surface;

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

// 0..1, smooth, one bump per unit
float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

#ifdef LOOSE
#include "loose_piece.gdshaderinc"
#endif

void vertex() {
#ifdef LOOSE
	bend(VERTEX, NORMAL, UV2);
#endif
	part_pos = VERTEX * VOXELS;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_pos = world_pos - MODEL_MATRIX[3].xyz;
	surface = clamp(int(round(COLOR.a * 255.0)), 0, MAX_SURFACES - 1);
}

void fragment() {
	vec3 albedo = COLOR.rgb * texture(albedo_tex, UV).rgb;
	float rough = surf_roughness[surface];
	float metal = surf_metallic[surface];
	float porous = surf_porous[surface];
	int grain = grained ? surf_grain[surface] : 0;

	// --- grain, as fine as the texels of the atlas: a quarter of the side of a voxel each.
	// Too small to see, it fades out
	vec2 texel = UV * vec2(textureSize(albedo_tex, 0));
	vec2 face = floor(texel);
	float seen = 1.0 - smoothstep(0.6, 1.6, max(fwidth(texel.x), fwidth(texel.y)));
	if (grain == GRAIN_BRUSHED) {
		float brushed = noise(part_pos * vec3(1.6, 0.06, 1.6)) - 0.5;
		float worn = noise(part_pos * 0.15) - 0.5;
		vec2 tilt = vec2(hash(vec3(face, 1.0)), hash(vec3(face, 2.0))) - 0.5;
		// Voxels only have six sides: lean them towards the round of the part, whose axis
		// stands at its origin, for a light that slides over blades, plates and helmets.
		vec3 round_out = vec3(part_pos.x, 0.0, part_pos.z) / max(length(part_pos.xz), 1.0);
		round_out = (VIEW_MATRIX * MODEL_MATRIX * vec4(round_out, 0.0)).xyz;
		NORMAL = normalize(NORMAL + round_out * 0.7 + vec3(tilt * 0.12 * seen, 0.0));
		// The places have no sky to mirror: a bright band over a dark ground stands in for
		// it. It only tints the metal, so it stays dark where there is no light.
		vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float slant = mirrored.y + (mirrored.x + mirrored.z) * 0.35 + brushed * 0.2 * seen;
		float sheen = smoothstep(-0.55, 0.15, slant) - 0.6 * smoothstep(0.2, 0.6, slant);
		albedo *= mix(0.38, 1.75, clamp(sheen, 0.0, 1.0)) * (1.0 + brushed * 0.12 * seen + worn * 0.1);
		rough = clamp(rough + brushed * 0.2 * seen + worn * 0.15, 0.08, 1.0);
		rough = max(rough, mix(0.65, 0.0, seen));   // from afar, single texels would sparkle
	} else if (grain == GRAIN_WOVEN) {
		float twill = mod(face.x + face.y, 3.0) < 1.0 ? -0.16 : 0.08;
		float worn = noise(part_pos * 0.2) - 0.5;
		albedo *= 1.0 + worn * 0.16 + (twill + (hash(vec3(face, 3.0)) - 0.5) * 0.14) * seen;
	} else if (grain == GRAIN_HIDE) {
		float worn = noise(part_pos * 0.3) - 0.5;
		float pores = hash(vec3(face, 4.0)) - 0.5;
		albedo *= 1.0 + worn * 0.35 + pores * 0.16 * seen;
		rough = clamp(rough - worn * 0.3 + pores * 0.12 * seen, 0.35, 1.0);
	} else if (grain == GRAIN_FIBRE) {
		float strand = noise(part_pos * vec3(0.9, 0.1, 0.9)) - 0.5;
		albedo *= 1.0 + strand * 0.3 * seen;
		rough = clamp(rough + strand * 0.2 * seen, 0.1, 1.0);
	} else if (grain == GRAIN_PITTED) {
		albedo *= 1.0 + (hash(vec3(face, 5.0)) - 0.5) * 0.18 * seen;
	}

	// --- mud: clumps of ~6 cm, denser near the ground
	if (dirt > 0.0) {
		float h = clamp(1.0 - local_pos.y / max(dirt_height, 0.01), 0.0, 1.0);
		float clump = hash(floor(local_pos * 16.0));
		float d = dirt * smoothstep(0.0, 0.6, h * 1.4 - clump * 0.6);
		albedo = mix(albedo, vec3(0.075, 0.05, 0.03), d * 0.85);
		rough = mix(rough, 0.95, d);
		metal = mix(metal, 0.0, d);
	}

	// --- wet: rain (tops catch more) or soaked under a water line
	float up = clamp(world_nrm.y * 0.5 + 0.5, 0.0, 1.0);
	float wet = wetness * mix(0.7, 1.0, up);
	wet = max(wet, 1.0 - smoothstep(wet_line - 0.03, wet_line + 0.03, world_pos.y));
	// porous things soak and darken a lot (hair, cloth, wood, stone): the water is inside,
	// they turn a little glossier. Skin and the like keep their colour but get a shiny film.
	// Metal is already smooth: water only beads on it.
	albedo *= mix(1.0, mix(0.9, 0.3, porous), wet);
	rough = mix(rough, mix(0.15, 0.45, porous), wet * (1.0 - metal));

	ALBEDO = albedo;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.5;
	EMISSION = glow_color * glow_energy;
	CLEARCOAT = wet * (1.0 - porous) * (1.0 - metal);
	CLEARCOAT_ROUGHNESS = 0.05;
#ifdef FADE
	ALPHA = 1.0 - fade;
#endif
}
