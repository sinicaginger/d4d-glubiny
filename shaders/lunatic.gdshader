shader_type spatial;
// Лунатики (SleepRig): та же рисовка, что у аниме-героя, но одной картинкой на всё тело
render_mode cull_disabled, specular_disabled;
#define ATLAS
#include "res://shaders/vrm_toon.gdshaderinc"
