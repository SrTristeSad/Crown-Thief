shader_type spatial;

uniform vec4 ground_color : source_color = vec4(0.32, 0.42, 0.28, 1.0);
uniform vec2 map_size = vec2(140.0);
uniform float variation : hint_range(0.0, 0.5) = 0.25;
uniform sampler2D terrain_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float texture_strength : hint_range(0.0, 1.0) = 0.0;

float crown_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float crown_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(crown_hash(i), crown_hash(i + vec2(1.0, 0.0)), u.x),
		mix(crown_hash(i + vec2(0.0, 1.0)), crown_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// World-sized broad and fine variations hide obvious square tiling
	// while preserving the authored terrain color and the flat mesh.
	vec2 p = (UV - vec2(0.5)) * map_size;
	float macro = crown_noise(p * 0.065);
	float detail = crown_noise(p * 0.34 + vec2(8.2, 4.1));
	float tone = 1.0 + variation * ((macro - 0.5) * 1.5 + (detail - 0.5) * 0.45);
	vec3 texture_color = texture(terrain_texture, p / 8.0).rgb;
	ALBEDO = clamp(ground_color.rgb * tone * mix(vec3(1.0), texture_color, texture_strength), vec3(0.0), vec3(1.0));
	ROUGHNESS = 1.0;
}
