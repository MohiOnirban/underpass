shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tile_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform bool laid_floor = true;
uniform vec3 strip_marks[7];
uniform vec4 tint : source_color = vec4(0.78, 0.74, 0.68, 1.0);

varying vec3 world_position;
varying vec3 world_normal;

vec3 neutral_stone(vec3 color) {
	return mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), 0.82);
}

vec3 strip_reflection(vec3 camera, vec2 ripple, float gloss, float rough) {
	vec3 incident = normalize(world_position - camera);
	vec3 film = normalize(vec3(ripple.x * 0.21, 1.0, ripple.y * 0.21));
	vec3 ray = reflect(incident, film);
	float reach = (3.20 - world_position.y) / max(0.08, ray.y);
	vec2 catchlight = world_position.xz + ray.xz * reach;
	float halo = rough * 0.62 + reach * 0.008;
	float fresnel = 0.10 + 0.90 * pow(clamp(1.0 + dot(incident, film), 0.0, 1.0), 4.0);
	vec3 reflected = vec3(0.0);
	for (int i = 0; i < 7; i++) {
		vec2 distance_to_strip = abs(catchlight - strip_marks[i].xz);
		float across = 1.0 - smoothstep(0.03, 0.09 + halo, distance_to_strip.x);
		float along = 1.0 - smoothstep(0.49, 0.72 + halo * 1.8, distance_to_strip.y);
		float power = i == 1 ? 0.0 : i == 3 ? 0.60 : 2.65;
		vec3 reflected_tint = i % 3 == 2 ? vec3(0.90, 0.96, 1.0) : vec3(1.0, 0.90, 0.72);
		reflected += reflected_tint * power * across * along;
	}
	return reflected * fresnel * gloss * smoothstep(0.07, 0.18, ray.y);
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
		float cells = ground.r * 0.54 + grain.b * 0.26 + ground.b * 0.20;
		float damp = smoothstep(0.37, 0.76, cells + edge * 0.125 + rain * 0.07);
		gloss = smoothstep(0.60, 0.86, cells + edge * 0.16 + rain * 0.092);
		vec3 tile = neutral_stone(texture(tile_color, point * 0.48 + vec2(0.08, 0.19)).rgb);
		float repair = smoothstep(0.49, 0.83, weather * 0.88 + (1.0 - ground.b) * 0.22);
		stone = mix(tile * 1.10, stone * 0.70, 0.09 + 0.79 * repair);
		vec2 slab = point / vec2(0.43, 0.43) + vec2(0.19, 0.41);
		vec2 cut = 0.5 - abs(fract(slab) - 0.5);
		vec2 antialias = max(fwidth(slab) * 0.65, vec2(0.012));
		vec2 seams = 1.0 - smoothstep(vec2(0.001), antialias + 0.008, cut);
		float joint = max(seams.x, seams.y) * (1.0 - repair * 0.93);
		stone *= mix(1.14, 0.59, damp) * (1.0 - joint * 0.19 + joint * grain.b * 0.075);
		rough = mix(0.78 - damp * 0.13, 0.19, gloss);
		rock_normal *= mix(0.48, 0.23, gloss);
		occlusion = mix(0.95, orm.r, 0.43 + edge * 0.34);
		stone *= 1.0 - 0.40 * smoothstep(4.16, 4.83, abs(point.x)) * (1.0 - rain * 0.35);
	} else {
		float seepage = texture(conditions, point * vec2(0.34, 0.065)).b;
		float damp = smoothstep(0.46, 0.79, weather * 0.59 + seepage * 0.54);
		stone *= mix(1.16, 0.52, damp);
		rough = mix(0.92, 0.68, damp) * mix(0.89, 1.0, orm.g);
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
	SPECULAR = laid_floor ? mix(0.34, 0.50, gloss) : 0.27;
	if (laid_floor && gloss > 0.10 && world_position.y < 0.04 && abs(world_position.z) < 18.0) {
		EMISSION = strip_reflection(INV_VIEW_MATRIX[3].xyz, rock_normal, gloss, rough);
	}
}
