shader_type spatial;
// Великое дерево (scripts/dungeon/12n9f_great_tree.gd) и вышка захватчиков издалека (12e2_captured.gd): цвет кубиков из вершин. Вдали — та же дымка, что у замков (castle.gdshader):
// силуэт проступает сквозь неё, а за её концом вершины подтянуты ближе, чтобы дерево не закрыл горизонт.
render_mode skip_vertex_transform;
#include "res://shaders/blight.gdshaderinc"
#include "res://shaders/far_haze.gdshaderinc"
uniform float far_seen = 0.8;
uniform float through = 0.0;    // сколько солнца просвечивает на теневую сторону
uniform vec3 tint : source_color = vec3(1.0);
uniform float glow = 0.0;       // светится сама: огонь на вышке
varying vec3 wp;
varying float up_m;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_m = wp.y - MODEL_MATRIX[3].y;
	vec3 v = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float d = length(v);
	// в проходе теней v считается от солнца, а не от камеры: там подтягивать нельзя, иначе тень далёкой постройки ложится рядом и едет за взглядом
	VERTEX = v * (!IN_SHADOW_PASS && d > far_fog.y ? (far_fog.y + (d - far_fog.y) * 0.02) / d : 1.0);
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	ALBEDO = blighted(pow(COLOR.rgb, vec3(2.2)) * tint, wp.xz);
	BACKLIGHT = ALBEDO * through;
	EMISSION = tint * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float far = distance(wp, CAMERA_POSITION_WORLD);
	float f = clamp(pow(smoothstep(far_fog.x, far_fog.y, far), far_fog.z) * far_fog.w, 0.0, 1.0);
	float seen = far_seen * smoothstep(1.0, 14.0, up_m) * exp(-max(far - far_fog.y, 0.0) / 700.0);
	FOG = vec4(far_col.rgb, max(min(f, 1.0 - seen * 0.55), low_mist(wp.y)));
}
