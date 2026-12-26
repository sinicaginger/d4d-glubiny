shader_type spatial;
render_mode cull_disabled;

uniform vec4 color_top : source_color = vec4(0.55, 0.88, 0.2, 1.0);     // Сочный кончик
uniform vec4 color_bottom : source_color = vec4(0.08, 0.32, 0.12, 1.0);  // Корень

// Настройки Toon-света, БЛИКОВ и теней
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.0;   // Порог жесткой тени
uniform float shadow_softness : hint_range(0.001, 0.5) = 0.02;  // Мягкость среза тени
uniform float backlight_str : hint_range(0.0, 2.0) = 0.6;       // Эффект просвечивания солнцем сзади

// Настройки Бликов (Specular)
uniform float specular_strength : hint_range(0.0, 2.0) = 0.5;   // Интенсивность блика
uniform float specular_shininess : hint_range(1.0, 128.0) = 32.0; // Размер блика (чем больше, тем меньше и острее)

// Глобальная позиция игрока
global uniform vec3 sgt_player_position;

// Приминание травы (Flattening)
uniform float flatten_radius : hint_range(0.1, 10.0, 0.05) = 1.2;  // Радиус приминания вокруг игрока
uniform float flatten_strength : hint_range(0.0, 5.0, 0.1) = 2.5;  // Сила приминания
uniform float flatten_floor : hint_range(0.0, 1.0, 0.05) = 0.1;   // Минимальная высота примятой травы

// Оптимизация по дистанции
uniform float max_distance : hint_range(10.0, 300.0, 1.0) = 80.0;       // Полное исчезновение
uniform float fade_distance : hint_range(1.0, 100.0, 1.0) = 15.0;       // Дистанция плавного уменьшения

// Ветер
uniform float deg_sway_pitch = 80.0;
uniform float deg_sway_yaw = 45.0;
uniform float wind_scale = 0.08;
uniform float wind_speed = 1.2;
uniform vec3 wind_direction = vec3(0.0, 0.0, -1.0);
uniform sampler2D wind_noise_texture : hint_default_white, repeat_enable;

varying float wind;

const vec3 UP = vec3(0.0, 1.0, 0.0);
const float DEG2RAD = (PI / 180.0);

mat3 mat3_from_axis_angle(float angle, vec3 axis) {
	float s = sin(angle);
	float c = cos(angle);
	float t = 1.0 - c;
	float x = axis.x;
	float y = axis.y;
	float z = axis.z;
	return mat3(
		vec3(t*x*x+c, t*x*y-s*z, t*x*z+s*y),
		vec3(t*x*y+s*z, t*y*y+c, t*y*z-s*x),
		vec3(t*x*z-s*y, t*y*z+s*z, t*z*z+c)
	);
}

void vertex() {
	NORMAL = UP; 
	vec3 vertex = VERTEX;
	
	// Честная мировая позиция травинки
	vec3 world_pos = (MODEL_MATRIX * vec4(vertex, 1.0)).xyz;
	
	// Дистанция строго в 2D-плоскости XZ относительно игрока
	float view_dist = distance(world_pos.xz, sgt_player_position.xz);

	// Оптимизация дистанции: отсекаем вершины за max_distance
	if (view_dist > max_distance) {
		VERTEX = vec3(0.0);
	} else {
		// Плавное уменьшение травы перед исчезновением (Distance Fade)
		float fade_factor = clamp((max_distance - view_dist) / fade_distance, 0.0, 1.0);
		
		// Расчет приминания (Flattening) от позиции игрока
		float dist_to_player = distance(world_pos, sgt_player_position);
		float flatten_factor = clamp(1.0 - (dist_to_player / flatten_radius), 0.0, 1.0);
		float flatten_amount = flatten_factor * flatten_strength;
		float flatten_scale = mix(1.0, flatten_floor, flatten_amount);

		vec3 wind_direction_normalized = normalize(wind_direction);
		float time = TIME * wind_speed;
		
		vec2 uv = world_pos.xz * wind_scale;
		uv += wind_direction_normalized.xz * time;
		
		// Примятая трава меньше поддается ветру
		float wind_response = 1.0 - (flatten_factor * 0.8);
		wind = pow(textureLod(wind_noise_texture, uv, 0.0).r, 2.0) * UV2.y * wind_response;
		
		mat3 to_model = inverse(mat3(MODEL_MATRIX));
		vec3 wind_forward = to_model * wind_direction_normalized;
		vec3 wind_right = normalize(cross(wind_forward, UP));
		
		float sway_pitch = ((deg_sway_pitch * DEG2RAD) * wind) + INSTANCE_CUSTOM.z;
		float sway_yaw = ((deg_sway_yaw * DEG2RAD) * sin(time) * wind) + INSTANCE_CUSTOM.w;
		
		mat3 rot_right = mat3_from_axis_angle(sway_pitch, wind_right);
		mat3 rot_forward = mat3_from_axis_angle(sway_yaw, wind_forward);
		
		// Применяем масштабы: фейд по дистанции + сжатие по высоте от приминания
		vertex.xz *= INSTANCE_CUSTOM.x * fade_factor;
		vertex.y *= INSTANCE_CUSTOM.y * fade_factor * flatten_scale;

		VERTEX = rot_right * rot_forward * vertex;

		COLOR = mix(color_bottom, color_top, UV2.y);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.4;
	SPECULAR = 0.5;
}

void light() {
	// Диффузный Toon-свет
	float NdotL = dot(NORMAL, LIGHT);
	float toon_light = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, NdotL);
	float backlight = max(0.0, dot(-LIGHT, VIEW)) * UV2.y * backlight_str;
	
	// Блик от солнца (Specular / Blinn-Phong)
	vec3 half_vector = normalize(LIGHT + VIEW);
	float NdotH = max(0.0, dot(NORMAL, half_vector));
	float spec = pow(NdotH, specular_shininess) * specular_strength * UV2.y;
	
	// Финальная сборка освещения с учетом теней (ATTENUATION)
	vec3 diffuse = ALBEDO * LIGHT_COLOR * (toon_light + backlight);
	vec3 specular = LIGHT_COLOR * spec;

	DIFFUSE_LIGHT += (diffuse + specular) * ATTENUATION;
}

//shader_type spatial;
//render_mode cull_disabled;
//
//uniform vec4 color_top : source_color = vec4(0.55, 0.88, 0.2, 1.0);     // Сочный кончик
//uniform vec4 color_bottom : source_color = vec4(0.08, 0.32, 0.12, 1.0);  // Корень
//
//// Настройки Toon-света, БЛИКОВ и теней
//uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.0;   // Порог жесткой тени
//uniform float shadow_softness : hint_range(0.001, 0.5) = 0.02;  // Мягкость среза тени
//uniform float backlight_str : hint_range(0.0, 2.0) = 0.6;       // Эффект просвечивания солнцем сзади
//
//// Настройки Бликов (Specular)
//uniform float specular_strength : hint_range(0.0, 2.0) = 0.5;   // Интенсивность блика
//uniform float specular_shininess : hint_range(1.0, 128.0) = 32.0; // Размер блика (чем больше, тем меньше и острее)
//
//// Глобальная позиция игрока
//global uniform vec3 sgt_player_position;
//
//// Приминание травы (Flattening)
//uniform float flatten_radius : hint_range(0.1, 10.0, 0.05) = 1.2;  // Радиус приминания вокруг игрока
//uniform float flatten_strength : hint_range(0.0, 5.0, 0.1) = 2.5;  // Сила приминания
//uniform float flatten_floor : hint_range(0.0, 1.0, 0.05) = 0.1;   // Минимальная высота примятой травы
//
//// Оптимизация по дистанции
//uniform float max_distance : hint_range(10.0, 300.0, 1.0) = 80.0;       // Полное исчезновение
//uniform float fade_distance : hint_range(1.0, 100.0, 1.0) = 15.0;       // Дистанция плавного уменьшения
//
//// Ветер
//uniform float deg_sway_pitch = 80.0;
//uniform float deg_sway_yaw = 45.0;
//uniform float wind_scale = 0.08;
//uniform float wind_speed = 1.2;
//uniform vec3 wind_direction = vec3(0.0, 0.0, -1.0);
//
//varying float wind;
//
//const vec3 UP = vec3(0.0, 1.0, 0.0);
//const float DEG2RAD = (PI / 180.0);
//
//mat3 mat3_from_axis_angle(float angle, vec3 axis) {
	//float s = sin(angle);
	//float c = cos(angle);
	//float t = 1.0 - c;
	//float x = axis.x;
	//float y = axis.y;
	//float z = axis.z;
	//return mat3(
		//vec3(t*x*x+c, t*x*y-s*z, t*x*z+s*y),
		//vec3(t*x*y+s*z, t*y*y+c, t*y*z-s*x),
		//vec3(t*x*z-s*y, t*y*z+s*z, t*z*z+c)
	//);
//}
//
//vec2 random2(vec2 p) {
	//return fract(sin(vec2(
		//dot(p, vec2(127.32, 231.4)),
		//dot(p, vec2(12.3, 146.3))
	//)) * 231.23);
//}
//
//float worley2(vec2 p) {
	//float dist = 1.0;
	//vec2 i_p = floor(p);
	//vec2 f_p = fract(p);
	//for(int y = -1; y <= 1; y++) {
		//for(int x = -1; x <= 1; x++) {
			//vec2 n = vec2(float(x), float(y));
			//vec2 diff = n + random2(i_p + n) - f_p;
			//dist = min(dist, length(diff));
		//}
	//}
	//return dist;
//}
//
//void vertex() {
	//NORMAL = UP; 
	//vec3 vertex = VERTEX;
	//
	//// Честная мировая позиция травинки
	//vec3 world_pos = (MODEL_MATRIX * vec4(vertex, 1.0)).xyz;
	//
	//// Дистанция строго в 2D-плоскости XZ относительно игрока
	//float view_dist = distance(world_pos.xz, sgt_player_position.xz);
//
	//// Оптимизация дистанции: отсекаем вершины за max_distance
	//if (view_dist > max_distance) {
		//VERTEX = vec3(0.0);
	//} else {
		//// Плавное уменьшение травы перед исчезновением (Distance Fade)
		//float fade_factor = clamp((max_distance - view_dist) / fade_distance, 0.0, 1.0);
		//
		//// Расчет приминания (Flattening) от позиции игрока
		//float dist_to_player = distance(world_pos, sgt_player_position);
		//float flatten_factor = clamp(1.0 - (dist_to_player / flatten_radius), 0.0, 1.0);
		//float flatten_amount = flatten_factor * flatten_strength;
		//float flatten_scale = mix(1.0, flatten_floor, flatten_amount);
//
		//vec3 wind_direction_normalized = normalize(wind_direction);
		//float time = TIME * wind_speed;
		//
		//vec2 uv = world_pos.xz * wind_scale;
		//uv += wind_direction_normalized.xz * time;
		//
		//// Примятая трава меньше поддается ветру
		//float wind_response = 1.0 - (flatten_factor * 0.8);
		//wind = pow(worley2(uv), 2.0) * UV2.y * wind_response;
		//
		//mat3 to_model = inverse(mat3(MODEL_MATRIX));
		//vec3 wind_forward = to_model * wind_direction_normalized;
		//vec3 wind_right = normalize(cross(wind_forward, UP));
		//
		//float sway_pitch = ((deg_sway_pitch * DEG2RAD) * wind) + INSTANCE_CUSTOM.z;
		//float sway_yaw = ((deg_sway_yaw * DEG2RAD) * sin(time) * wind) + INSTANCE_CUSTOM.w;
		//
		//mat3 rot_right = mat3_from_axis_angle(sway_pitch, wind_right);
		//mat3 rot_forward = mat3_from_axis_angle(sway_yaw, wind_forward);
		//
		//// Применяем масштабы: фейд по дистанции + сжатие по высоте от приминания
		//vertex.xz *= INSTANCE_CUSTOM.x * fade_factor;
		//vertex.y *= INSTANCE_CUSTOM.y * fade_factor * flatten_scale;
//
		//VERTEX = rot_right * rot_forward * vertex;
//
		//COLOR = mix(color_bottom, color_top, UV2.y);
	//}
//}
//
//void fragment() {
	//ALBEDO = COLOR.rgb;
	//ROUGHNESS = 0.4;
	//SPECULAR = 0.5;
//}
//
//void light() {
	//// Диффузный Toon-свет
	//float NdotL = dot(NORMAL, LIGHT);
	//float toon_light = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, NdotL);
	//float backlight = max(0.0, dot(-LIGHT, VIEW)) * UV2.y * backlight_str;
	//
	//// Блик от солнца (Specular / Blinn-Phong)
	//vec3 half_vector = normalize(LIGHT + VIEW);
	//float NdotH = max(0.0, dot(NORMAL, half_vector));
	//float spec = pow(NdotH, specular_shininess) * specular_strength * UV2.y; // Блик проявляется ближе к кончикам (UV2.y)
	//
	//// Финальная сборка освещения с учетом теней (ATTENUATION)
	//vec3 diffuse = ALBEDO * LIGHT_COLOR * (toon_light + backlight);
	//vec3 specular = LIGHT_COLOR * spec;
//
	//DIFFUSE_LIGHT += (diffuse + specular) * ATTENUATION;
//}