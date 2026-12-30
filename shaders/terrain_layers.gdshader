shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grass_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 grass_color : source_color = vec4(0.27, 0.36, 0.17, 1.0);
uniform vec4 soil_color : source_color = vec4(0.31, 0.22, 0.13, 1.0);
uniform vec4 rock_color : source_color = vec4(0.43, 0.43, 0.40, 1.0);
uniform float texture_scale = 8.0;
varying float terrain_height;
varying float terrain_slope;
varying vec3 world_position;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	terrain_height = VERTEX.y;
	terrain_slope = 1.0 - NORMAL.y;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tiled_uv = UV * texture_scale;
	float macro_noise = noise2(world_position.xz * 0.075);
	float fine_noise = noise2(world_position.xz * 0.8) * 0.55 + noise2(world_position.xz * 1.9) * 0.45;
	float slope_rock = smoothstep(0.24, 0.64, terrain_slope + macro_noise * 0.12);
	float high_rock = smoothstep(10.0, 16.0, terrain_height) * 0.48;
	float rock_mask = clamp(max(slope_rock, high_rock), 0.0, 1.0);
	float soil_mask = (1.0 - rock_mask) * (0.22 + smoothstep(0.34, 0.78, 1.0 - fine_noise) * 0.24);
	vec3 grass = texture(grass_texture, tiled_uv).rgb * grass_color.rgb;
	vec3 soil = texture(soil_texture, tiled_uv * 0.83).rgb * soil_color.rgb;
	vec3 rock = texture(rock_texture, tiled_uv * 1.37).rgb * rock_color.rgb;
	vec3 base = mix(grass, soil, soil_mask);
	base = mix(base, rock, rock_mask);
	float fleck = 0.92 + fine_noise * 0.16;
	ALBEDO = base * fleck;
	ROUGHNESS = mix(0.94, 0.78, rock_mask);
	METALLIC = 0.0;
}
