shader_type spatial;
render_mode unshaded, cull_back;
uniform bool tyre;
uniform vec3 centre;
varying float fade;
void vertex(){
	fade=smoothstep(2.8,6.,distance(CAMERA_POSITION_WORLD,centre));
}
void fragment(){
	// Opaque coverage samples keep the depth test and avoid transparency sorting.
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	float coverage=fract(52.982*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))));
	if(coverage>=fade*((tyre?.19:.055)+.81*rim)) discard;
	ALBEDO=mix(tyre?vec3(.49,.55,.57):vec3(.78,.86,.88),vec3(.97,.99,1.),rim);
}
