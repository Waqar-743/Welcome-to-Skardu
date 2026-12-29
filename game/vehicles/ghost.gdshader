shader_type spatial;
render_mode unshaded, cull_back;
// All surfaces use the same screen-space coverage. Back faces and layers
// behind the silhouette cannot fill holes in the nearest surface.
void fragment(){
	vec2 p=floor(FRAGCOORD.xy);
	float coverage=fract(52.982*fract(dot(p,vec2(.06711056,.00583715))));
	if(coverage>.42) discard;
	float edge=pow(1.-max(dot(NORMAL,VIEW),0.),2.);
	ALBEDO=mix(vec3(.20,.53,.63),vec3(.62,.94,1.),edge)*(.72+.28*NORMAL.y);
}
