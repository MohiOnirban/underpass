shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.8, 0.76, 0.67, 1.0);
uniform vec2 mapping = vec2(0.274, 0.74);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 axis = abs(world_normal);
	vec2 point = world_position.xz;
	if (axis.y < max(axis.x, axis.z)) {
		point = vec2(axis.x > axis.z ? world_position.z : world_position.x, -world_position.y);
	}
	vec2 scan = point * mapping;
	float broad = texture(conditions, point * vec2(0.078, 0.25) + vec2(0.21, 0.17)).r;
	float runoff = texture(conditions, point * vec2(0.78, 0.084)).g;
	float narrow = texture(conditions, point * vec2(2.45, 0.26) + vec2(0.12, 0.0)).b;
	float foot = 1.0 - smoothstep(0.05, 0.52, world_position.y);
	float top = smoothstep(2.65, 3.42, world_position.y);
	float deposit = smoothstep(0.37, 0.73, 0.56 * broad + 0.30 * runoff + narrow * 0.14 + foot * 0.18 + top * 0.12);
	float leak = smoothstep(0.48, 0.78, runoff * 0.73 + narrow * 0.26 + top * 0.11);
	vec3 color = texture(albedo_map, scan).rgb * tint.rgb;
	color *= mix(vec3(1.0), vec3(0.45, 0.39, 0.29), deposit * 0.60 + leak * 0.30);
	vec3 orm = texture(arm_map, scan).rgb;
	vec2 stone_normal = (texture(normal_map, scan).xy * 2.0 - 1.0) * 0.45;
	vec2 dx = dFdx(scan);
	vec2 dy = dFdy(scan);
	vec3 view_dx = dFdx(VERTEX);
	vec3 view_dy = dFdy(VERTEX);
	vec3 tangent = view_dx * dy.y - view_dy * dx.y;
	vec3 bitangent = view_dy * dx.x - view_dx * dy.x;
	float orientation = sign(dx.x * dy.y - dy.x * dx.y);
	if (length(tangent) > 0.000001 && length(bitangent) > 0.000001) {
		NORMAL = normalize(NORMAL * sqrt(max(0.1, 1.0 - dot(stone_normal, stone_normal)))
			+ normalize(tangent) * stone_normal.x * orientation
			+ normalize(bitangent) * stone_normal.y * orientation);
	}
	ALBEDO = color;
	AO = mix(0.72, 1.0, orm.r) * (1.0 - 0.29 * foot - 0.13 * top);
	AO_LIGHT_AFFECT = 0.32;
	ROUGHNESS = mix(0.60, 0.37, leak) * mix(0.70, 1.0, orm.g) + deposit * 0.18;
	SPECULAR = 0.38;
}
