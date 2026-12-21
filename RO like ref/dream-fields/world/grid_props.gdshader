// Биллиборд для растительности в MultiMesh: спрайт всегда развёрнут к камере,
// низ спрайта стоит на земле, верхушка покачивается на ветру.
// INSTANCE_CUSTOM: x = случайная фаза ветра, y = номер кадра атласа,
// z = случайный разброс яркости, w = 0.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec2 sprite_size = vec2(1.0, 1.0);
uniform float atlas_tiles = 2.0;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.08;
uniform float wind_speed = 1.3;
uniform float tint_variation : hint_range(0.0, 0.5) = 0.16;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

varying float v_tint;

void vertex() {
	mat4 m = MODEL_MATRIX;
	vec3 origin = m[3].xyz;
	float scale = max(length(m[0].xyz), 0.0001);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(INV_VIEW_MATRIX[0].xyz);

	v_tint = INSTANCE_CUSTOM.z;

	// кадр атласа
	float frame = floor(INSTANCE_CUSTOM.y + 0.5);
	vec2 cell = vec2(mod(frame, atlas_tiles), floor(frame / atlas_tiles));
	float inset = 0.5 / (atlas_tiles * 32.0);
	UV = (clamp(UV, vec2(inset), vec2(1.0 - inset)) + cell) / atlas_tiles;

	// покачивание: чем выше точка спрайта, тем сильнее
	float h = clamp(VERTEX.y + 0.5, 0.0, 1.0);
	vec2 wind_dir = vec2(0.85, 0.53);
	float phase = TIME * wind_speed + INSTANCE_CUSTOM.x * 6.2831853
		+ origin.x * 0.7 + origin.z * 0.5;
	float sway = sin(phase) * wind_strength * h * h;
	vec3 pos = origin
		+ right * (VERTEX.x * sprite_size.x * scale + sway * sprite_size.y * scale * wind_dir.x)
		+ up * (h * sprite_size.y * scale);

	NORMAL = vec3(0.0, 1.0, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < alpha_cut) {
		discard;
	}
	ALBEDO = c.rgb * (1.0 + (v_tint - 0.5) * tint_variation * 2.0);
}
