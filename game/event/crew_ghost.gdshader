shader_type spatial;
// Same translucent shell and depth pass as ghost.gdshader. Only the transfers
// can face either way in the baked mesh.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
#include "res://event/crews.gdshaderinc"
uniform vec3 centre;
uniform float show = 1.;
varying float fade;
varying flat float plate;
void vertex(){
	fade=smoothstep(2.8,6.,distance(CAMERA_POSITION_WORLD,centre))*show;
	plate=0.;
	if(UV.y>.624 && UV.y<.735)
		plate=(abs(NORMAL.x)>.5 ? NORMAL.x*VERTEX.x : NORMAL.z)<0. ? -1. : 1.;
	if(fade<=0.) VERTEX=vec3(0.);
}
void fragment(){
	if((plate<0.)==FRONT_FACING) discard;
	if(plate!=0.){
		ALBEDO=crew_strip(UV,crew_row)*vec3(.72,.95,1.);
		ALPHA=fade*.72;
	}else{
		float rim=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
		vec3 up=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
		ALBEDO=mix(vec3(.24,.56,.60)*(.78+.32*up.y),vec3(.86,1.,1.),rim);
		ALPHA=fade*(.34+.52*rim);
	}
}
