shader_type spatial;
render_mode cull_disabled;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D grain : source_color, filter_linear_mipmap;
uniform float brakes;
uniform bool rubber;
varying vec3 local;
varying float moving;
uniform vec4 instruments;
uniform float sweep;
uniform bool sloped;
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
void vertex(){
	local=VERTEX;
	moving=step(1.5,UV.x);
	if(UV.x>1.5){
		float tag=round(UV.x);
		vec2 pivot=vec2(.39,1.08);
		float a=-instruments.x;
		if(tag==3. || tag==4.){
			pivot=vec2(tag==3.?.292:.49,1.198);
			a=2.28-4.56*(tag==3.?instruments.y:instruments.z);
		}
		if(tag==5.){
			VERTEX.x+=.029*floor((instruments.w-1.)*.5);
			VERTEX.z+=.035*mod(instruments.w,2.);
			a=0.;
		}
		if(tag>=6.){pivot=vec2(tag==6.?-.526:.144,1.24); a=sweep;}
		VERTEX.xy=pivot+turn(a)*(VERTEX.xy-pivot);
		if(tag>=6.) VERTEX.z=(sloped?-.78:-.626)+(VERTEX.y-1.19)*(sloped?.55:.135);
		UV.x=.5;
	}
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 grain_rgb=texture(grain,UV).rgb;
	float label=1.-step(.32,UV.y);
	vec3 paint=COLOR.rgb*grain_rgb;
	float dirt=(1.-label)*smoothstep(.2,.97,(rubber?.5:1.15-local.y)+grain_rgb.r*.32);
	ALBEDO=mix(paint,vec3(.37,.255,.155)*grain_rgb,dirt*.54);
	ROUGHNESS=.31+.5*dirt;
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	EMISSION=panorama(r,ROUGHNESS)*(.04+.13*pow(1.-max(dot(VIEW,NORMAL),0.),3.))*(1.-dirt)*(1.-label);
	EMISSION+=moving*(.135+COLOR.rgb*.46)+COLOR.rgb*.082;
	if(COLOR.r>.7 && COLOR.g<.01) EMISSION+=vec3(1.,.038,.008)*brakes;
}
