shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(0.38, 0.38, 0.36, 1.0);
uniform bool on_floor = false;

float random(vec2 point) {
	return fract(sin(dot(point, vec2(83.4, 123.8))) * 43758.5453);
}

float noise(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(random(cell), random(cell + vec2(1, 0)), blend.x),
		mix(random(cell + vec2(0, 1)), random(cell + vec2(1, 1)), blend.x), blend.y);
}

void fragment() {
	vec2 point = (UV - 0.5) * 2.0;
	float wide = noise(UV * vec2(12.2, 8.2));
	float fine = noise(UV * vec2(92.0, 65.0));
	float shape = 1.03 - length(point * vec2(1.0, 1.19)) + (wide - 0.55) * 0.51 + (fine - 0.5) * 0.10;
	float feather = smoothstep(0.03, 0.24, shape);
	vec3 substrate = texture(aggregate, UV * (on_floor ? 0.86 : 1.48)).rgb;
	if (on_floor) {
		ALBEDO = tint.rgb * mix(vec3(0.12), substrate, 0.39);
		ROUGHNESS = mix(0.32, 0.46, wide);
		SPECULAR = 0.25;
		ALPHA = feather * (0.21 + 0.46 * smoothstep(0.34, 0.79, wide));
	} else {
		float fissures = noise(UV * vec2(34.0, 9.2));
		float pores = pow(fine, 1.4);
		ALBEDO = tint.rgb * substrate * (0.52 + 0.58 * fine);
		ROUGHNESS = 0.84;
		SPECULAR = 0.16;
		ALPHA = feather * (0.15 + 0.62 * smoothstep(0.35, 0.68, wide * 0.39 + fissures * 0.31 + pores * 0.38));
	}
}
