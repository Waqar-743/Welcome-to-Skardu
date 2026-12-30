shader_type spatial;
// Draws nothing but depth, so the shell behind it shows only its nearest surface.
render_mode unshaded, cull_back, blend_add, depth_draw_always, shadows_disabled, fog_disabled;
uniform vec3 centre;
uniform float show = 1.;
void vertex(){
	if(distance(CAMERA_POSITION_WORLD,centre)<2.8 || show<=0.) VERTEX=vec3(0.);
}
void fragment(){
	ALBEDO=vec3(0.);
	ALPHA=.01;
}
