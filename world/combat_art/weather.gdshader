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
	vec2 scan = point * mapping + vec2(0.072, 0.025);
	float broad = texture(conditions, point * vec2(0.078, 0.25) + vec2(0.21, 0.17)).r;
	float runoff = texture(conditions, point * vec2(0.78, 0.104)).r;
	float narrow = texture(conditions, point * vec2(2.85, 0.20) + vec2(0.12, 0.0)).r;
	float foot = 1.0 - smoothstep(0.05, 0.52, world_position.y);
	float top = smoothstep(2.48, 3.42, world_position.y);
	float deposit = smoothstep(0.39, 0.79, broad * 0.67 + runoff * 0.15 + narrow * 0.18 + foot * 0.24 + top * 0.10);
	float leak = smoothstep(0.43, 0.76, runoff * 0.68 + narrow * 0.21 + top * 0.22);
	vec3 raw = texture(albedo_map, scan).rgb;
	vec3 color = mix(raw, vec3(dot(raw, vec3(0.299, 0.587, 0.114))), 0.60) * tint.rgb;
	color *= mix(vec3(1.0), vec3(0.47, 0.42, 0.36), min(0.88, deposit * 0.64 + leak * 0.39));
	vec3 orm = texture(arm_map, scan).rgb;
	vec2 stone_normal = (texture(normal_map, scan).xy * 2.0 - 1.0) * 0.67;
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
	AO = mix(0.68, 1.0, orm.r) * (1.0 - 0.23 * foot - 0.095 * top);
	AO_LIGHT_AFFECT = 0.22;
	ROUGHNESS = clamp(orm.g * 0.64 + 0.18 + deposit * 0.20 - leak * 0.18, 0.25, 0.80);
	SPECULAR = 0.43;
}
