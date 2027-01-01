shader_type spatial;
// То же, когда лунатик тает
render_mode cull_back, specular_disabled, depth_prepass_alpha;
#define ATLAS
#define FADE
#include "res://shaders/vrm_toon.gdshaderinc"
