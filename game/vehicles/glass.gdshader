shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D grain : source_color;
global uniform float wetness;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec2 p=local.xy-vec2(local.x<.06?-.563:.132,1.242);
	float arc=length(p);
	float edge=smoothstep(.42,.53,arc)+1.-smoothstep(.03,.14,arc);
	float across=abs(local.x)>.64 && local.z>-.45 ? local.z : local.x;
	float noise=texture(grain,vec2(fract(across*.76),.665+.31*fract(local.y*2.1))).r;
	float dirt=min(1.,edge)*smoothstep(.12,.59,1.-noise);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float inside=1.-smoothstep(1.38,1.8,length(VERTEX));
	float grazing=1.-abs(dot(VIEW,NORMAL));
	ALBEDO=mix(vec3(.06,.083,.1),vec3(.55,.44,.33),dirt);
	ROUGHNESS=.18+.35*dirt;
	EMISSION=(.34+.32*grazing)*panorama(r,.15)+dirt*.134;
	ALPHA=mix(.51+.18*grazing,.063,inside)+dirt*(.21+wetness*.21);
}
