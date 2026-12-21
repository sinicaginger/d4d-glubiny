shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, shadows_disabled, world_vertex_coords;

uniform vec3 color : source_color;
uniform vec3 color2 : source_color;
uniform sampler2D noise;
uniform float noiseScale = 20.0;

uniform float wind_strength : hint_range(0.0, 1.0) = 0.08;
uniform float wind_speed = 1.5;
uniform vec2 wind_direction = vec2(1.0, 0.4);

varying vec3 worldPos;

void vertex() {
	worldPos = VERTEX; // Мировые координаты благодаря world_vertex_coords

	// (1.0 - UV.y) гарантирует, что верхушка (UV.y = 0) гнется, а корень (UV.y = 1) неподвижен
	float height_factor = 1.0 - UV.y;
	float sway = sin(TIME * wind_speed + dot(worldPos.xz, wind_direction)) * wind_strength;
	
	VERTEX.x += sway * height_factor;
	VERTEX.z += sway * height_factor * 0.5;
}

void fragment() {
	// Получаем значение шума для вариации цвета по миру
	float noise_val = texture(noise, worldPos.xz / noiseScale).r;
	
	// 1. Градиент по высоте (от корня к верхушке)
	vec3 height_color = mix(color, color2, 1.0 - UV.y);
	
	// 2. Мягко подмешиваем вариацию шума (на 20%), чтобы цвет кустов различался на местности
	vec3 final_color = mix(height_color, height_color * (0.8 + noise_val * 0.4), 0.5);

	ALBEDO = final_color;

	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}