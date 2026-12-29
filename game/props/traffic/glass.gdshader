shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform samplerCube skyline : filter_linear;
void fragment() {
	float f = pow(1. - abs(dot(NORMAL, VIEW)), 4.);
	vec3 dir = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	ALBEDO = vec3(.04,.066,.075);
	EMISSION = texture(skyline,dir).rgb * (.61+.32*f);
	ALPHA = .29 + .51*f;
	ROUGHNESS = .16;
}
