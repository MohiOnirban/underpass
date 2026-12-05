shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tile_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tile_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tile_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform bool laid_floor = true;
uniform vec3 strip_marks[7];
uniform vec4 tint : source_color = vec4(0.78, 0.74, 0.68, 1.0);

varying vec3 world_position;
varying vec3 world_normal;

vec3 neutral_stone(vec3 color) {
	return mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), 0.65);
}

vec3 strip_reflection(vec3 camera, vec2 ripple, float gloss, float rough) {
	vec3 incident = normalize(world_position - camera);
	vec3 film = normalize(vec3(ripple.x * 0.11, 1.0, ripple.y * 0.11));
	vec3 ray = reflect(incident, film);
	float reach = (strip_marks[0].y - 0.08 - world_position.y) / max(0.05, ray.y);
	vec2 catchlight = world_position.xz + ray.xz * reach;
	float halo = rough * 0.48 + reach * 0.005;
	float fresnel = 0.22 + 0.78 * pow(clamp(1.0 + dot(incident, film), 0.0, 1.0), 3.0);
	vec3 reflected = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		vec2 distance_to_strip = abs(catchlight - strip_marks[i].xz);
		float across = 1.0 - smoothstep(0.04, 0.13 + halo, distance_to_strip.x);
		float along = 1.0 - smoothstep(0.49, 0.76 + halo * 1.8, distance_to_strip.y);
		float power = i == 1 ? 0.0 : i == 3 ? 1.65 : 2.35;
		vec3 reflected_tint = i % 3 == 2 ? vec3(0.79, 0.92, 1.0) : vec3(1.0, 0.95, 0.83);
		reflected += reflected_tint * power * across * along;
	}
	// The open stair mouth also contributes a long, cool reflection when viewed down the passage.
	float out_distance = (17.8 - sign(ray.z) * world_position.z) / max(0.04, abs(ray.z));
	vec2 mouth = (world_position + out_distance * ray).xy;
	float aperture = (1.0 - smoothstep(3.65, 4.83, abs(mouth.x))) *
		(1.0 - smoothstep(1.43, 3.34, mouth.y)) * smoothstep(0.2, 2.0, out_distance);
	reflected = reflected * smoothstep(0.04, 0.15, ray.y) + vec3(0.10, 0.15, 0.20) * aperture;
	return reflected * fresnel * gloss;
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
	vec2 scan = point * 0.53;
	vec4 ground = texture(conditions, point * vec2(0.113, 0.087));
	vec4 grain = texture(conditions, point * vec2(0.43, 0.29) + vec2(0.17, 0.43));
	vec3 stone;
	vec3 orm;
	vec2 rock_normal;
	float rough;
	float gloss = 0.0;
	float occlusion;
	if (laid_floor && world_normal.y > 0.5) {
		vec2 tile = scan + vec2(0.08, 0.19);
		stone = neutral_stone(texture(tile_color, tile).rgb);
		orm = texture(tile_arm, tile).rgb;
		rock_normal = texture(tile_normal, tile).xy * 2.0 - 1.0;
		float edge = smoothstep(2.05, 4.43, abs(point.x));
		float rain = smoothstep(11.3, 18.0, abs(point.y));
		float dip_z = abs(fract((point.y + 2.9) / 6.3) - 0.5) * 6.3;
		float dip = 1.0 - smoothstep(0.53, 1.82, length(vec2((point.x - 0.33) * 1.05, dip_z)));
		float cells = ground.r * 0.68 + grain.r * 0.22 + ground.b * 0.10 + edge * 0.13 + rain * 0.10 + dip * 0.085;
		float damp = smoothstep(0.41, 0.68, cells);
		float basin = smoothstep(0.54, 0.70, cells + (grain.b - 0.5) * 0.08);
		// Standing water leaves the recessed joints readable at the edges of the pooled area.
		gloss = basin * mix(0.53, 1.0, smoothstep(0.30, 0.80, orm.r));
		stone = mix(stone, vec3(dot(stone, vec3(0.299, 0.587, 0.114))), damp * 0.35);
		stone *= mix(1.62, 1.06, damp) * mix(1.0, 0.78, smoothstep(4.28, 4.87, abs(point.x)));
		rough = mix(clamp(orm.g * 0.75 + 0.19, 0.53, 0.86), 0.18, gloss);
		rock_normal *= mix(0.72, 0.19, gloss);
		occlusion = mix(0.93, orm.r, 0.39 + edge * 0.21);
	} else {
		stone = neutral_stone(texture(stone_color, scan).rgb);
		orm = texture(stone_arm, scan).rgb;
		rock_normal = (texture(stone_normal, scan).xy * 2.0 - 1.0) * 0.64;
		float damp = smoothstep(0.38, 0.78, ground.r * 0.68 + grain.g * 0.38);
		stone *= mix(1.42, 0.77, damp);
		rough = mix(0.89, 0.43, damp) * mix(0.82, 1.0, orm.g);
		occlusion = orm.r;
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
	SPECULAR = laid_floor ? mix(0.32, 0.53, gloss) : 0.38;
	if (gloss > 0.05 && world_position.y < 0.04 && abs(world_position.z) < 18.0) {
		vec2 ripple = (grain.rb - 0.5) * 0.20 + rock_normal * 0.65;
		EMISSION = strip_reflection(INV_VIEW_MATRIX[3].xyz, ripple, gloss, rough);
	}
}
