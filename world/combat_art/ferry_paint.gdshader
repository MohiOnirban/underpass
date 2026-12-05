shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform vec4 enamel : source_color = vec4(0.55, 0.55, 0.52, 1.0);
uniform sampler2D oxide : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D conditions : repeat_enable, filter_linear_mipmap;
uniform float abrasion = 0.30;
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 axis = abs(local_normal);
	vec2 surface = local_point.xy;
	if (axis.y > max(axis.x, axis.z)) {
		surface = local_point.xz;
	} else if (axis.x > axis.z) {
		surface = local_point.zy;
	}
	vec2 mapped = surface * vec2(1.23, 1.11);
	vec3 scan = texture(oxide, mapped).rgb;
	vec3 pbr = texture(orm, mapped).rgb;
	float oxidation = texture(conditions, surface * vec2(0.60, 0.18)).b;
	float worn = smoothstep(0.64, 0.94, oxidation * 0.57 + pbr.b * 0.35 + pbr.g * 0.28);
	float chips = smoothstep(0.48, 0.82, 0.59 * pbr.b + 0.39 * pbr.g + oxidation * 0.28);
	float salt = texture(conditions, surface * vec2(1.47, 0.22)).g;
	vec3 underlying = mix(scan * vec3(0.75, 0.55, 0.40), vec3(0.095, 0.085, 0.070), worn * 0.32);
	vec3 coating = enamel.rgb * (0.76 + 0.23 * pbr.r + 0.21 * salt);
	ALBEDO = mix(coating, underlying,
		abrasion * (worn * 0.62 + chips * 0.38));
	AO = 0.75 + 0.25 * pbr.r;
	ROUGHNESS = clamp(0.48 + worn * 0.28 + chips * 0.12, 0.43, 0.90);
	METALLIC = 0.21 + abrasion * chips * 0.36;
	SPECULAR = 0.44;
}
