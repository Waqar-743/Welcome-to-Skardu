shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, fog_disabled;
uniform bool tyre;
uniform vec3 centre;
uniform float show = 1.;
varying float fade;
void vertex(){
	fade=smoothstep(2.8,6.,distance(CAMERA_POSITION_WORLD,centre))*show;
	if(fade<=0.) VERTEX=vec3(0.);
}
void fragment(){
	float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 up=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	ALBEDO=mix(tyre?vec3(.12,.30,.33):vec3(.24,.56,.60)*(.78+.32*up.y),vec3(.86,1.,1.),rim);
	ALPHA=fade*((tyre?.46:.34)+.52*rim);
}
