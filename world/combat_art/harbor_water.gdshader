shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 ferry_position;
varying vec3 sea;

void vertex() {
	sea = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 point = sea.xz;
	float wave_a = sin(dot(point, vec2(2.3, 1.7)) + TIME * 0.89);
	float wave_b = sin(dot(point, vec2(-1.8, 4.48)) - TIME * 1.32);
	float wave_c = sin(dot(point, vec2(0.61, 10.25)) + TIME * 1.87);
	vec3 wave_normal = normalize(vec3(0.11 * wave_a + 0.067 * wave_b,
		1.0, 0.072 * wave_a + 0.10 * wave_b + 0.057 * wave_c));
	NORMAL = normalize(mat3(VIEW_MATRIX) * wave_normal);
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - sea);
	float grazing = pow(1.0 - max(0.0, dot(eye, wave_normal)), 3.5);
	float steel = (wave_a * 0.42 + wave_b * 0.26 + 0.68) * (0.55 + 0.45 * wave_c);
	vec2 boat = point - ferry_position.xz;
	float lamplight = (1.0 - smoothstep(2.89, 9.50, boat.y)) * step(2.55, boat.y)
		* (1.0 - smoothstep(0.2, 5.20, abs(boat.x + 1.9 + wave_b * 1.4)));
	ALBEDO = mix(vec3(0.035, 0.048, 0.052), vec3(0.094, 0.132, 0.152), steel);
	ROUGHNESS = 0.30 + 0.11 * wave_b;
	METALLIC = 0.24;
	SPECULAR = 0.55;
	EMISSION = grazing * vec3(0.048, 0.064, 0.082)
		+ lamplight * vec3(0.24, 0.16, 0.068) * smoothstep(0.48, 1.04, steel);
}
