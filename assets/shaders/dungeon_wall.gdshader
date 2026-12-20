shader_type spatial;
render_mode blend_mix, cull_back, diffuse_lambert, specular_disabled;

/// Fades wall alpha when the player is close AND on the camera side of the wall.
/// The isometric camera is in the +X+Z direction.
///
/// wall_is_z_axis is set per-material from GDScript (1.0 for N/S walls, 0.0 for E/W).
/// Using a uniform rather than deriving from the face normal ensures the top face of
/// each wall box uses the same axis as its side faces.
///
/// dungeon_player_pos is updated every frame via
/// RenderingServer.global_shader_parameter_set("dungeon_player_pos", ...).

global uniform vec3 dungeon_player_pos;

uniform float near_threshold  : hint_range(0.5, 6.0) = 2.0;
uniform float fade_start      : hint_range(1.0, 8.0) = 4.0;
uniform vec4  albedo          : source_color = vec4(0.32, 0.27, 0.23, 1.0);
/// 1.0 for N/S walls (check dz), 0.0 for E/W walls (check dx).
uniform float wall_is_z_axis  = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dx   = world_pos.x - dungeon_player_pos.x;
	float dz   = world_pos.z - dungeon_player_pos.z;
	float dist = sqrt(dx * dx + dz * dz);

	// Z-axis wall (N/S): occludes when fragment is south of player (dz > 0).
	// X-axis wall (E/W): occludes when fragment is east  of player (dx > 0).
	float camera_side = wall_is_z_axis > 0.5 ? step(0.0, dz) : step(0.0, dx);

	ALBEDO = albedo.rgb;
	ALPHA  = mix(1.0, smoothstep(near_threshold, fade_start, dist), camera_side);
}
