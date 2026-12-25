shader_type spatial;
// Вода надмира, когда по краям мира океан (world.tres → «Край мира: пляж и океан», код — 07f2_coast.gd).
// Озёра — прежняя ровная вода, океан — мелководье, глубина, рябь и прибой.
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform sampler2D ground : filter_linear, repeat_disable;   // r — высота земли по клеткам, g — океан (1) или озеро (0)
uniform sampler2D waves_t : filter_linear_mipmap_anisotropic, repeat_enable;   // rgb — рельеф ряби, a — шум
uniform float map_m = 640.0;
uniform float water_level = -2.5;
uniform float bottom = -8.5;
uniform vec4 water_color : source_color = vec4(0.15, 0.45, 0.85, 1.0);
uniform vec4 ocean_shallow : source_color = vec4(0.27, 0.78, 0.76, 1.0);
uniform vec4 ocean_color : source_color = vec4(0.03, 0.25, 0.47, 1.0);
uniform vec4 ocean_foam_color : source_color = vec4(1.0);
uniform float ocean_waves = 0.7;
uniform float ocean_wave_size = 14.0;
uniform float ocean_speed = 1.0;
uniform float ocean_foam = 0.8;
uniform float swash = 0.18;   // на сколько метров по высоте отступает волна
uniform float ocean_haze = 0.7;
uniform vec4 fog_col : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform vec4 fog_par = vec4(10.0, 350.0, 0.66, 1.0);   // начало, конец, кривая, густота
uniform float fog_energy = 1.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wp.xz / map_m;
	vec2 g = texture(ground, uv).rg;
	// за краем карты — открытый океан
	vec2 o = max(abs(uv - 0.5) - 0.5, vec2(0.0)) * map_m;
	float out_m = clamp(max(o.x, o.y) / 10.0, 0.0, 1.0);
	float depth = water_level - mix(g.r, bottom, out_m);
	float sea = max(g.g, step(0.0001, out_m));

	float t = TIME * ocean_speed;
	vec2 p = wp.xz / ocean_wave_size;
	vec4 w1 = texture(waves_t, p + vec2(0.021, 0.013) * t);
	vec4 w2 = texture(waves_t, vec2(p.y, -p.x) * 0.43 + vec2(-0.011, 0.017) * t);
	vec4 w3 = texture(waves_t, p * 0.11 + vec2(0.003, -0.004) * t);
	float far = distance(CAMERA_POSITION_WORLD, wp);
	vec2 slope = ((w1.xy - 0.5) + (w2.xy - 0.5) * 1.3 + (w3.xy - 0.5) * 1.2) * ocean_waves * sea * mix(1.0, 0.35, smoothstep(30.0, 260.0, far));
	slope *= smoothstep(0.0, 0.6, depth);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x, 1.0, slope.y)), 0.0)).xyz);

	// прибой: волна то отступает по песку, то возвращается; вдоль берега — не в такт
	float ph = w3.a * 9.0 + texture(waves_t, wp.xz / 210.0).a * 14.0;
	float tide = swash * (0.5 - 0.5 * sin(t * 0.9 + ph)) ;
	float edge = depth - tide;
	float lace = w1.a * 0.6 + w2.a * 0.7;
	float foam = (1.0 - smoothstep(0.0, 0.06 + 0.16 * lace, edge)) * 0.95;
	// гребни, идущие к берегу
	float crest = sin(depth * 7.0 + t * 1.1 + ph * 0.7);
	foam = max(foam, smoothstep(0.78, 1.0, crest) * smoothstep(0.4, 0.75, lace) * smoothstep(0.1, 0.3, edge) * (1.0 - smoothstep(0.8, 1.6, depth)) * 0.8);
	foam *= ocean_foam * sea;

	vec3 col = mix(ocean_shallow.rgb, ocean_color.rgb, 1.0 - exp(-max(depth, 0.0) * 0.34));
	col *= 0.92 + 0.2 * (w3.a - 0.5) + 0.12 * (lace - 0.65);
	float a = mix(0.3, 1.0, 1.0 - exp(-max(depth, 0.0) * 1.1));
	a = max(a, smoothstep(0.55, 0.9, depth / max(water_level - bottom, 0.1)));
	a = max(a, foam) * smoothstep(0.0, 0.015, edge);
	ALBEDO = mix(water_color.rgb, mix(col, ocean_foam_color.rgb, foam), sea);
	ALPHA = mix(0.78, a, sea);
	ROUGHNESS = mix(0.15, mix(0.2, 0.8, foam), sea);
	SPECULAR = mix(0.8, mix(0.5, 0.2, foam), sea);
	// озёра тают в дымке, как всё вокруг, океан — не до конца
	float haze = clamp(pow(smoothstep(fog_par.x, fog_par.y, far), fog_par.z) * fog_par.w, 0.0, 1.0);
	FOG = vec4(fog_col.rgb * fog_energy, haze * mix(1.0, ocean_haze, sea));
}
