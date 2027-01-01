// Храм издалека: силуэт проступает сквозь дымку, как у великих деревьев (great_tree.gdshader)
#include "res://shaders/far_haze.gdshaderinc"
uniform float far_seen = 0.8;
vec3 ch_pull(vec3 v, bool shadow) {
	float d = length(v);
	return v * (!shadow && d > far_fog.y ? (far_fog.y + (d - far_fog.y) * 0.02) / d : 1.0);
}
vec4 ch_fog(vec3 w, vec3 eye, float up) {
	float d = distance(w, eye);
	float f = clamp(pow(smoothstep(far_fog.x, far_fog.y, d), far_fog.z) * far_fog.w, 0.0, 1.0);
	float seen = far_seen * smoothstep(1.0, 14.0, up) * exp(-max(d - far_fog.y, 0.0) / 700.0);
	return vec4(far_col.rgb, max(min(f, 1.0 - seen * 0.55), low_mist(w.y)));
}
