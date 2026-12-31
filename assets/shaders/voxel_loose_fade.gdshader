// A loose piece, seen through: fade 0 (solid) to 1 (gone). See voxel_surface.gdshaderinc.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_burley, specular_schlick_ggx;

uniform float fade : hint_range(0.0, 1.0) = 0.0;

#define FADE
#define LOOSE
#include "voxel_surface.gdshaderinc"
