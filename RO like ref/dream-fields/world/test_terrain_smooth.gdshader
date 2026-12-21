shader_type spatial;

uniform sampler2D texture_grass : source_color;
uniform sampler2D texture_dirt : source_color;
uniform float uv_scale = 10.0;

void fragment() {
	vec2 scaled_uv = UV * uv_scale;
	vec4 grass = texture(texture_grass, scaled_uv);
	vec4 dirt = texture(texture_dirt, scaled_uv);
	
	// COLOR.b — это синий канал из Vertex Color (Bob)
	// COLOR.g — зеленый канал
	float mask = COLOR.b; 
	
	ALBEDO = mix(grass.rgb, dirt.rgb, mask);
}