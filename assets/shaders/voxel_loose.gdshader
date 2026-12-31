// A piece of a character that swings, see loose_piece.gdshaderinc.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#define LOOSE
#include "voxel_surface.gdshaderinc"
