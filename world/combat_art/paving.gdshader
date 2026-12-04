shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tile_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform bool laid_floor = true;
uniform vec4 tint : source_color = vec4(0.78, 0.74, 0.68, 1.0);

varying vec3 world_position;
varying vec3 world_normal;

vec3 neutral_stone(vec3 color) {
	return mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), 0.82);
}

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
	vec2 scan = point * vec2(0.46, 0.51);
	vec2 rotated = vec2(point.x * 0.394 - point.y * 0.285, point.x * 0.285 + point.y * 0.394);
	vec4 ground = texture(conditions, point * vec2(0.093, 0.056));
	vec4 grain = texture(conditions, rotated * 0.24 + vec2(0.17, 0.43));
	float weather = smoothstep(0.22, 0.77, ground.r * 0.57 + grain.g * 0.53);
	vec3 stone = neutral_stone(texture(stone_color, scan).rgb);
	vec3 orm = texture(stone_arm, scan).rgb;
	vec2 rock_normal = texture(stone_normal, scan).xy * 2.0 - 1.0;
	float rough = orm.g;
	float gloss = 0.0;
	float occlusion = orm.r;
	if (laid_floor && world_normal.y > 0.5) {
		float edge = smoothstep(2.2, 4.65, abs(point.x));
		float rain = smoothstep(12.5, 19.0, abs(point.y));
		float cells = ground.g * 0.45 + grain.r * 0.31 + ground.b * 0.23;
		float damp = smoothstep(0.34, 0.69, cells + edge * 0.12 + rain * 0.12);
		gloss = smoothstep(0.52, 0.73, cells + edge * 0.18 + rain * 0.14);
		vec3 tile = neutral_stone(texture(tile_color, point * 0.48 + vec2(0.08, 0.19)).rgb);
		float repair = smoothstep(0.38, 0.82, weather + (1.0 - ground.b) * 0.20);
		stone = mix(tile * 0.80, stone * 0.70, 0.18 + 0.70 * repair);
		stone *= mix(1.11, 0.58, damp);
		rough = mix(0.80, 0.115, gloss);
		rock_normal *= mix(0.46, 0.105, gloss);
		occlusion = mix(0.95, orm.r, 0.43 + edge * 0.34);
		stone *= 1.0 - 0.40 * smoothstep(4.16, 4.83, abs(point.x)) * (1.0 - rain * 0.35);
	} else {
		float seepage = texture(conditions, point * vec2(0.34, 0.065)).b;
		float damp = smoothstep(0.46, 0.79, weather * 0.59 + seepage * 0.54);
		stone *= mix(1.16, 0.52, damp);
		rough = mix(0.87, 0.47, damp) * mix(0.84, 1.0, orm.g);
		rock_normal *= 0.46;
	}
	vec2 dx = dFdx(scan);
	vec2 dy = dFdy(scan);
	vec3 view_dx = dFdx(VERTEX);
	vec3 view_dy = dFdy(VERTEX);
	vec3 tangent = view_dx * dy.y - view_dy * dx.y;
	vec3 bitangent = view_dy * dx.x - view_dx * dy.x;
	float orientation = sign(dx.x * dy.y - dy.x * dx.y);
	if (length(tangent) > 0.000001 && length(bitangent) > 0.000001) {
		NORMAL = normalize(NORMAL * sqrt(max(0.1, 1.0 - dot(rock_normal, rock_normal)))
			+ normalize(tangent) * rock_normal.x * orientation
			+ normalize(bitangent) * rock_normal.y * orientation);
	}
	ALBEDO = stone * tint.rgb;
	AO = mix(0.65, 1.0, occlusion);
	AO_LIGHT_AFFECT = 0.22;
	ROUGHNESS = rough;
	SPECULAR = mix(0.40, 0.57, gloss);
}
