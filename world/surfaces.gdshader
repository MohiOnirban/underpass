shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.38, 0.42, 0.40, 1.0);
uniform sampler2D albedo_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D arm_map : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool scanned = false;
uniform vec2 map_scale = vec2(0.5);
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.92;
uniform float relief : hint_range(0.0, 2.0) = 0.75;
uniform float moisture : hint_range(0.0, 1.0) = 0.0;
uniform float streaks : hint_range(0.0, 1.0) = 0.0;
uniform float metalness : hint_range(0.0, 1.0) = 0.0;
uniform bool local_mapping = false;
uniform float sheen : hint_range(0.0, 1.0) = 0.34;
uniform float neutralize : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
varying vec3 local_position;
varying vec3 local_normal;

float hash21(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 point) {
	vec2 cell = floor(point);
	vec2 offset = fract(point);
	vec2 fade = offset * offset * (3.0 - 2.0 * offset);
	float low = mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), fade.x);
	float high = mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), fade.x);
	return mix(low, high, fade.y);
}

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 position = local_mapping ? local_position : world_position;
	vec3 projection_normal = local_mapping ? local_normal : world_normal;
	vec3 axis = abs(projection_normal);
	vec2 point = position.xz;
	if (axis.y < max(axis.x, axis.z)) {
		point = vec2(axis.x > axis.z ? position.z : position.x, -position.y);
	}
	vec2 uv = point * map_scale;
	vec2 uv_x = dFdx(uv);
	vec2 uv_y = dFdy(uv);
	vec3 view_x = dFdx(VERTEX);
	vec3 view_y = dFdy(VERTEX);
	float mottling = noise2(point * 1.5 + vec2(world_position.x * 0.24, 1.3));
	float patches = noise2(point * 0.49 + world_position.x * 0.29);
	float grime = smoothstep(0.32, 0.8, patches * 0.8 + mottling * 0.29);
	float runoff = noise2(point * vec2(9.0, 0.54) + vec2(6.0, world_position.z * 0.11));
	runoff += 0.2 * noise2(point * vec2(26.0, 2.5));
	float shafts = smoothstep(0.55, 1.02, runoff) * (0.35 + 0.65 * grime);
	float damp = moisture * smoothstep(0.19, 0.85, patches * 0.54 + mottling * 0.46);
	vec3 color = base_color.rgb;
	float material_roughness = roughness;
	float ambient_occlusion = 1.0;
	if (scanned) {
		vec3 maps = textureGrad(arm_map, uv, uv_x, uv_y).rgb;
		vec3 scanned_color = textureGrad(albedo_map, uv, uv_x, uv_y).rgb;
		float value = dot(scanned_color, vec3(0.299, 0.587, 0.114));
		color *= mix(scanned_color, vec3(value), neutralize);
		material_roughness *= maps.g;
		ambient_occlusion = mix(0.7, 1.0, maps.r);
		vec2 grain_normal = textureGrad(normal_map, uv, uv_x, uv_y).xy * 2.0 - 1.0;
		float grain_height = sqrt(max(0.075, 1.0 - dot(grain_normal, grain_normal)));
		vec3 tangent = view_x * uv_y.y - view_y * uv_x.y;
		vec3 bitangent = view_y * uv_x.x - view_x * uv_y.x;
		float handedness = sign(uv_x.x * uv_y.y - uv_y.x * uv_x.y);
		if (length(tangent) > 0.000001 && length(bitangent) > 0.000001) {
			NORMAL = normalize(NORMAL * grain_height
				+ normalize(tangent) * grain_normal.x * relief * handedness
				+ normalize(bitangent) * grain_normal.y * relief * handedness);
		}
	}
	float dirt = clamp(wear * grime * 0.71 + streaks * shafts, 0.0, 0.84);
	color *= mix(vec3(1.0), vec3(0.25, 0.20, 0.15), dirt);
	color *= 1.0 - 0.28 * damp;
	ALBEDO = color;
	AO = ambient_occlusion;
	AO_LIGHT_AFFECT = 0.47;
	ROUGHNESS = clamp(mix(material_roughness, 0.23, damp * 0.82) + dirt * 0.14, 0.16, 1.0);
	METALLIC = metalness * (1.0 - dirt * 0.67);
	SPECULAR = mix(sheen, 0.50, moisture * 0.36);
}
