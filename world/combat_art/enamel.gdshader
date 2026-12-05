shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint_scan : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 enamel : source_color = vec4(0.41, 0.51, 0.58, 1.0);

void fragment() {
	vec2 scan = mat2(vec2(2.43, 2.13), vec2(-2.13, 2.43)) * UV;
	vec3 color = texture(paint_scan, scan).rgb;
	vec3 packed = texture(paint_arm, scan).rgb;
	float oxidation = smoothstep(0.12, 0.24, max(0.0, color.r - color.b)) * 0.37;
	float recess = 0.0;
	if (COLOR.r > 0.5) {
		float side = 1.0 - abs(COLOR.g - 0.5) * 2.0;
		float rim = smoothstep(0.06, 0.12, min(COLOR.b, side));
		vec2 grid = UV / vec2(0.025, 0.025);
		grid.x += 0.5 * mod(floor(grid.y), 2.0);
		float hole = length(fract(grid) - 0.5);
		float smoothing = min(0.21, max(0.02, length(fwidth(UV / 0.025)) * 0.5));
		float resolvable = 1.0 - smoothstep(0.13, 0.68, length(fwidth(UV / 0.025)));
		recess = (1.0 - smoothstep(0.17 - smoothing, 0.17 + smoothing, hole)) * rim * resolvable;
	}
	float wear = 1.0 - packed.r;
	vec3 clean = enamel.rgb * (0.55 + 0.36 * packed.r);
	vec3 rust = mix(vec3(0.16, 0.08, 0.04), color * 0.93, 0.75);
	ALBEDO = mix(clean, rust, oxidation) * mix(1.0, 0.22, recess);
	METALLIC = mix(0.31, 0.05, oxidation);
	ROUGHNESS = mix(0.33 + packed.g * 0.31, 0.85, oxidation);
	SPECULAR = mix(0.48, 0.29, wear);
	AO = mix(1.0, 0.57, recess);
	NORMAL_MAP = texture(paint_normal, scan).xyz;
	NORMAL_MAP_DEPTH = 0.29;
}
