shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.38, 0.42, 0.40, 1.0);
uniform vec4 grout_color : source_color = vec4(0.12, 0.15, 0.14, 1.0);
uniform int pattern = 0;
uniform float wear : hint_range(0.0, 1.0) = 0.45;
uniform float roughness : hint_range(0.0, 1.0) = 0.92;

varying vec3 world_position;
varying vec3 world_normal;

float hash21(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 point) {
	vec2 cell = floor(point);
	vec2 offset = fract(point);
	vec2 smooth_offset = offset * offset * (3.0 - 2.0 * offset);
	float low = mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), smooth_offset.x);
	float high = mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), smooth_offset.x);
	return mix(low, high, smooth_offset.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 axis = abs(world_normal);
	vec2 point = world_position.xz;
	if (axis.y < max(axis.x, axis.z)) {
		point = vec2(axis.x > axis.z ? world_position.z : world_position.x, world_position.y);
	}
	float smears = noise2(point * vec2(2.4, 0.74) + vec2(6.0, 1.8));
	float speckle = noise2(point * 112.0);
	float pitting = noise2(point * 20.0 + vec2(11.0, 23.0));
	float damp = smoothstep(0.44, 0.84, noise2(point * 0.37) * 0.78 + smears * 0.35);
	float grit = 1.0 + (pitting - 0.5) * 0.24 + (speckle - 0.5) * 0.16;
	vec3 color = base_color.rgb * grit * (1.0 - 0.5 * damp * wear);
	color = mix(color, color * vec3(0.76, 0.88, 0.86), damp * wear);
	if (pattern == 1 || pattern == 2) {
		vec2 tile_scale = pattern == 1 ? vec2(2.0, 3.1) : vec2(1.7, 1.7);
		vec2 tile_point = point * tile_scale;
		if (pattern == 1) {
			tile_point.x += mod(floor(tile_point.y), 2.0) * 0.5;
		}
		vec2 cell = floor(tile_point);
		vec2 sides = min(fract(tile_point), 1.0 - fract(tile_point));
		float edge = min(sides.x, sides.y);
		float chipped = 0.012 + max(0.0, pitting - 0.68) * 0.13;
		float ceramic = smoothstep(chipped, chipped + 0.016, edge);
		color *= 0.81 + 0.30 * hash21(cell);
		color *= 0.94 + 0.08 * smoothstep(0.03, 0.08, edge);
		color = mix(grout_color.rgb * (0.77 + 0.30 * pitting), color, ceramic);
		ROUGHNESS = min(1.0, roughness + (1.0 - ceramic) * 0.27);
	} else {
		ROUGHNESS = roughness;
	}
	ALBEDO = color;
}
