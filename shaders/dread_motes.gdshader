shader_type spatial;
// Пылинки, искры и дымка перехода, весь код в dread_bits.gdshaderinc
render_mode skip_vertex_transform, unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;
#define MOTES
#include "res://shaders/dread_bits.gdshaderinc"
