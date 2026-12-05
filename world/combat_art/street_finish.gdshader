shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D masonry : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform vec4 aggregate : source_color = vec4(0.67, 0.65, 0.59, 1.0);
uniform float remaining_paint = 0.38;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wall = vec2(world_position.x + world_position.z * 0.81, world_position.y);
	vec3 color = texture(masonry, UV).rgb;
	float frost = texture(conditions, wall * vec2(0.14, 0.19)).r;
	float soot = texture(conditions, wall * vec2(0.52, 0.126)).b;
	float scale = texture(conditions, wall * vec2(1.06, 0.49)).g;
	float rising_damp = 1.0 - smoothstep(3.1, 6.2, wall.y);
	float deposit = smoothstep(0.42, 0.80, soot * 0.56 + scale * 0.27 + frost * 0.17 + rising_damp * 0.13);
	float eroded = smoothstep(0.32, 0.75, frost * 0.80 + scale * 0.26);
	float value = dot(color, vec3(0.299, 0.587, 0.114));
	vec3 unsaturated = mix(vec3(value), color, remaining_paint * (1.0 - eroded * 0.70));
	ALBEDO = (unsaturated * aggregate.rgb * mix(0.72, 1.68, eroded) + 0.037 * eroded)
		* mix(vec3(1.0), vec3(0.43, 0.41, 0.39), deposit);
	NORMAL_MAP = texture(detail_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.63;
	ROUGHNESS = 0.89;
	SPECULAR = 0.20;
}
