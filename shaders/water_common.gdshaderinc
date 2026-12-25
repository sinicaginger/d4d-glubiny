// ВОДА: общее для озёр и океана (water.gdshader) и отмытого мазутного озера (oil_lake.gdshader).
// Настройки — config/water.tres (WaterDef), передаёт scripts/dungeon/07f3_water.gd. Пары vec2: x — озеро, y — океан.
uniform sampler2D ripple_t : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D caustics_t : filter_linear_mipmap, repeat_enable;
uniform vec2 clear_m = vec2(2.2, 3.0);
uniform vec2 waves = vec2(0.55, 0.9);
uniform vec2 foam_k = vec2(0.5, 0.8);
uniform vec2 surf_m = vec2(0.4, 4.0);      // набег волны, м по берегу
uniform vec2 shore_slope = vec2(0.25, 0.045);   // уклон берега: метры по песку → метры глубины
uniform float wave_size = 7.0;
uniform float wave_speed = 1.0;
uniform vec2 wave_dir = vec2(1.0, 0.0);
uniform float wave_far = 0.35;
uniform float reflect_k = 0.6;
uniform float glitter = 0.7;
uniform float caustics = 0.5;
uniform float caustics_size = 4.0;
uniform vec3 foam_color : source_color = vec3(1.0);
uniform float foam_width = 0.6;
uniform float foam_size = 3.0;
uniform float foam_lace = 0.6;
uniform float pixels = 0.0;
uniform vec4 hero = vec4(0.0, -1000.0, 0.0, 0.0);   // место и сила кругов

struct Water {
	vec3 color;
	float alpha;
	vec3 normal;    // в мире
	float rough;
	float spec;
};

// wp — место на воде, depth — глубина под ним, steep — уклон дна, sea — 0 озеро, 1 океан
Water water_at(vec3 wp, float depth, float steep, float sea, vec3 shallow, vec3 deep, vec3 eye) {
	Water o;
	vec2 p = wp.xz;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	if (pixels > 0.0) {
		p = (floor(p / pixels) + 0.5) * pixels;
	}
	vec3 v = eye - wp;
	float far = length(v);
	v /= max(far, 0.001);
	float t = TIME * wave_speed;

	// рябь: три слоя одной картинки, разный размер и ход — повтора не видно
	mat2 turn = mat2(vec2(wave_dir.x, -wave_dir.y), vec2(wave_dir.y, wave_dir.x));
	vec2 q = turn * p / wave_size;
	vec2 qx = turn * dx / wave_size;
	vec2 qy = turn * dy / wave_size;
	mat2 r2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 s1 = textureGrad(ripple_t, q + vec2(-0.06, 0.012) * t, qx, qy).xy - 0.5;
	vec2 s2 = textureGrad(ripple_t, r2 * q * 0.47 + vec2(-0.031, -0.017) * t, r2 * qx * 0.47, r2 * qy * 0.47).xy - 0.5;
	vec2 s3 = textureGrad(ripple_t, q * 0.09 + vec2(-0.006, 0.004) * t, qx * 0.09, qy * 0.09).xy - 0.5;
	vec2 slope = (s1 * 0.8 + (s2 * r2) * 1.0 + s3 * 0.9) * turn;
	slope *= mix(waves.x, waves.y, sea) * mix(1.0, wave_far, smoothstep(20.0, 220.0, far)) * smoothstep(-0.05, 0.5, depth);

	// круги от героя
	float ring = 0.0;
	if (hero.w > 0.0) {
		vec2 hd = p - hero.xz;
		float hl = length(hd);
		float hw = hero.w * (1.0 - smoothstep(0.6, 3.6, hl)) * smoothstep(0.15, 0.5, hl);
		float ph = hl * 7.5 - TIME * 6.0;
		slope += hd / max(hl, 0.01) * cos(ph) * hw * 0.35;
		ring = smoothstep(0.75, 1.0, sin(ph)) * hw * (1.0 - smoothstep(1.2, 3.0, hl));
	}
	o.normal = normalize(vec3(slope.x, 1.0, slope.y));

	// прибой: вода то отступает по песку, то возвращается, вдоль берега не в такт
	float drift = textureLod(foam_t, p / 61.0, 5.0).r * 9.0 + textureLod(foam_t, p.yx / 173.0, 5.0).r * 14.0;
	float k = mix(shore_slope.x, shore_slope.y, sea);
	// где дно уходит вниз круто, прибоя почти нет: иначе под отступившую воду можно заглянуть сбоку
	float calm = min(1.0, 1.5 * k / max(steep, 0.001));
	float edge = depth - mix(surf_m.x, surf_m.y, sea) * k * calm * calm * (0.5 - 0.5 * sin(t * 0.9 + drift));
	edge = max(edge, depth * smoothstep(0.7, 1.8, depth / max(v.y, 0.02)));   // издалека и сбоку — тоже
	float e = max(edge, 0.0);

	// пена: полоса у кромки и редкие гребни, что идут к берегу
	vec2 fq = p / foam_size + slope * 0.12;
	vec2 fo = vec2(0.013, -0.009) * t;
	float lace = textureGrad(foam_t, fq + fo, dx / foam_size, dy / foam_size).r;
	float lace2 = textureGrad(foam_t, r2 * fq * 0.61 - fo, r2 * dx * 0.61 / foam_size, r2 * dy * 0.61 / foam_size).r;
	float net = clamp(max(lace, lace2 * 0.9) * 1.25, 0.0, 1.0);
	float w = foam_width * max(k, 0.06);
	float band = 1.0 - smoothstep(0.0, w, e);
	float foam = max(1.0 - smoothstep(0.0, w * 0.22, e), smoothstep(1.0 - band, 1.15 - band * 0.6, mix(1.0, net, foam_lace)) * band);
	float crest = smoothstep(0.72, 1.0, sin(edge / k * 0.32 + t * 1.1 + drift * 0.7)) * smoothstep(w * 0.5, w * 2.0, e) * (1.0 - smoothstep(k * 12.0, k * 26.0, e));
	foam = max(foam, crest * smoothstep(0.3, 0.7, net) * mix(0.35, 0.85, sea));
	foam = max(foam * mix(foam_k.x, foam_k.y, sea), ring * 0.5);

	// толща: чем глубже и чем положе взгляд, тем меньше видно дно
	float thick = e / clamp(v.y, 0.3, 1.0) * 0.75;
	float clear = mix(clear_m.x, clear_m.y, sea);
	float murk = 1.0 - exp(-thick * 3.0 / clear);
	o.color = mix(shallow, deep, 1.0 - exp(-e * 2.4 / clear));
	o.color *= 1.0 + (s2.x + s3.y) * 0.35 * min(mix(waves.x, waves.y, sea), 1.0);
	o.alpha = mix(0.18, 1.0, murk);

	// свет на дне: место сдвинуто взглядом вглубь, поэтому сетка лежит на дне, а не на воде
	float cs = caustics * (1.0 - smoothstep(18.0, 60.0, far)) * smoothstep(0.03, 0.25, e) * exp(-e * 3.0 / clear);
	if (cs > 0.01) {
		vec2 b = p - v.xz / max(v.y, 0.35) * e * 0.75 + slope * 0.6;
		vec2 cx = dx / caustics_size;
		vec2 cy = dy / caustics_size;
		float c1 = textureGrad(caustics_t, b / caustics_size + vec2(0.021, 0.013) * t, cx, cy).r;
		float c2 = textureGrad(caustics_t, r2 * b / caustics_size * 0.83 - vec2(0.017, 0.023) * t, r2 * cx, r2 * cy).r;
		float c = min(c1 + 0.12, c2 + 0.12) * 1.7 + c1 * c2;
		c = clamp((c - 0.2) * cs * 1.5, 0.0, 0.8);
		o.color = mix(o.color, vec3(1.0, 1.0, 0.92), c);
		o.alpha = max(o.alpha, c * 0.7);
	}

	// отражение: на воду под ногами смотрим насквозь, вдали она зеркало
	float fres = pow(1.0 - clamp(dot(v, o.normal), 0.0, 1.0), 4.0);
	o.alpha = max(o.alpha, fres * reflect_k);
	o.color = mix(o.color, foam_color, foam);
	o.alpha = max(o.alpha, foam) * smoothstep(0.0, 0.02 + k * 0.05, edge);
	o.rough = mix(mix(0.28, 0.06, glitter), 0.85, foam);
	o.spec = mix(reflect_k, 0.1, foam);
	return o;
}
