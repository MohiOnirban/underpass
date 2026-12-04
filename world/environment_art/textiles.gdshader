shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D weave_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rug_photo : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 fabric : source_color = vec4(0.38, 0.20, 0.14, 1.0);
uniform vec4 thread : source_color = vec4(0.62, 0.48, 0.35, 1.0);
uniform vec2 repeat_count = vec2(4.0, 4.0);
uniform int pattern = 0;

float stripe(float coordinate, float width) {
	return 1.0 - smoothstep(width * 0.6, width, abs(coordinate));
}

void fragment() {
	vec2 point = UV;
	vec2 repeats = point * repeat_count;
	vec3 weave = texture(weave_color, repeats).rgb;
	vec3 tint = fabric.rgb;
	float border = min(min(point.x, 1.0 - point.x), min(point.y, 1.0 - point.y));
	if (pattern == 1) {
		vec2 offset = abs(fract(repeats * 1.45) - 0.5);
		float soft_line = stripe(offset.x, 0.17) * 0.6 + stripe(offset.y, 0.15) * 0.6;
		float seam = max(stripe(offset.x - 0.26, 0.035), stripe(offset.y - 0.28, 0.032));
		tint = mix(tint, thread.rgb, min(0.82, soft_line * 0.55 + seam * 0.57));
	} else if (pattern == 3) {
		float stitch = max(stripe(border - 0.026, 0.009), stripe(fract(repeats.x * 0.9) - 0.5, 0.046));
		tint = mix(tint, thread.rgb, 0.48 * stitch);
	}
	float wear = clamp((0.5 + 0.25 * sin(point.x * 17.0 + point.y * 6.2))
		* (0.65 + 0.35 * cos(point.y * 27.4 + point.x * 7.1)) + weave.g * 0.32, 0.0, 1.0);
	if (pattern == 2) {
		vec3 photo_color = texture(rug_photo, point).rgb;
		float fraying = smoothstep(0.0, 0.022, border + (weave.r - 0.45) * 0.019);
		ALBEDO = photo_color * fabric.rgb * mix(0.65, 0.97, wear) * mix(0.72, 1.0, fraying);
		NORMAL_MAP_DEPTH = 0.48;
		ROUGHNESS = 0.96;
		SPECULAR = 0.14;
	} else {
		ALBEDO = tint * (0.47 + 1.06 * weave.r) * mix(0.51, 1.12, wear);
		NORMAL_MAP_DEPTH = 0.31;
		ROUGHNESS = 0.91;
		SPECULAR = 0.18;
	}
	NORMAL_MAP = texture(weave_normal, repeats).rgb;
}
