shader_type spatial;
render_mode cull_disabled;

uniform sampler2D fabric : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
global uniform float wetness;
varying vec3 strand;
varying float skin;
varying float hair;

void vertex() {
	// Alpha is an integer material ID packed in two bits.
	float kind = round(COLOR.a * 3.);
	skin = float(kind == 1.);
	hair = float(kind == 2.);
	strand = MODELVIEW_NORMAL_MATRIX * TANGENT;
}

void fragment() {
	vec3 tint = texture(fabric, UV).rgb * COLOR.rgb;
	float name = step(.95, COLOR.a);
	float rim = 1. - max(dot(normalize(NORMAL), VIEW), 0.);
	// Ambient occlusion on downward-facing folds and on the underside of the chin.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.)).y;
	tint *= mix(.68, 1.03, smoothstep(-.9, .6, up));
	ALBEDO = tint * (1. - (.23 - .14 * skin) * wetness);
	ROUGHNESS = .86 - .22 * skin - .32 * hair - .18 * wetness;
	EMISSION = tint * (.055 + .28 * name + .08 * skin);
	EMISSION += skin * tint * vec3(.21, .065, .035) * rim * rim;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float wrap = .23 * skin;
	vec3 energy = LIGHT_COLOR * ATTENUATION / PI;
	DIFFUSE_LIGHT += ALBEDO * energy * max(0., (nl + wrap) / (1. + wrap));
	vec3 half_dir = normalize(VIEW + LIGHT);
	float gloss = pow(max(0., dot(NORMAL, half_dir)), mix(12., 43., wetness));
	if (hair > .5) {
		float tilt = dot(normalize(strand + .07 * NORMAL), half_dir);
		gloss = pow(max(0., 1. - tilt * tilt), 26.) * .012;
	} else {
		gloss *= .019 + .039 * skin;
	}
	SPECULAR_LIGHT += energy * max(nl, 0.) * gloss * (1. + wetness * 1.25);
}
