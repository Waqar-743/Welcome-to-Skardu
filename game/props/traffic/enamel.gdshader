shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform samplerCube skyline : filter_linear;
varying vec3 panel;
varying vec2 finish;

void vertex() {
	panel = VERTEX;
	finish = CUSTOM0.rg;
}

void fragment() {
	vec3 wear = texture(albedo_tex, UV).rgb;
	float dust = (1. - smoothstep(.21, .8, panel.y + .13 * (wear.g - .7))) * (1. - finish.g);
	vec3 color = COLOR.rgb * mix(vec3(.91), wear, .58);
	color *= mix(1.,.7,smoothstep(.36,.62,color.g));   // white paint clips in full sun
	ALBEDO = mix(color, vec3(.27,.22,.16), dust * .17);
	ROUGHNESS = clamp(finish.x - .12 + dust*.31 + .07*(1.-wear.g), .21, .89);
	METALLIC = finish.y;
	float coat = smoothstep(.03,.13,max(color.r,max(color.g,color.b)));
	float fresnel = pow(1. - abs(dot(VIEW,NORMAL)), 4.);
	vec3 dir = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	EMISSION = texture(skyline,dir).rgb * (.048+.23*fresnel) * (coat+.54*finish.y) * (1.-.77*dust);
	// Daylight scattered by the cabin. The inside panels otherwise receive
	// only a fraction of the sky illumination through tinted glazing.
	float interior = (1.-smoothstep(.59,.72,abs(panel.x))) * (1.-smoothstep(1.21,1.53,abs(panel.z)));
	EMISSION += ALBEDO * interior * 1.1;
}
