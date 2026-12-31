shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D grain : source_color;
global uniform float wetness;
varying vec3 local;
uniform float phase;
uniform float grime;
uniform float tint_strength = .32;
uniform float soak;             // water just thrown over the screen, wiped off within two seconds
uniform float banner = 9.;      // top edge of the windscreen, which carries the event name
uniform vec3 ink;
uniform float sun_visibility = 1.;
float hash(vec2 p){vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
// Beads sit in a jittered grid and appear one after another once the blade has passed. xy bend, z cover.
vec3 beads(vec2 at,float age){
	vec2 cell=floor(at);
	float h=hash(cell);
	float k=hash(cell+17.3);
	float grown=smoothstep(k*2.6,k*2.6+.10,age);
	float r=(.13+.29*h*h)*grown;
	vec2 d=(fract(at)-.5-(vec2(h,k)-.5)*(.9-2.*r))/max(r,.001);
	float cover=(1.-smoothstep(.72,1.,length(d)))*step(.001,r)*step(.35,hash(cell+5.1));
	return vec3(d,cover);
}
varying float outside;
varying float front;
uniform float axle = 1.18;
uniform int dent_count = 0;
uniform vec4 dents[6];
uniform vec4 pushes[6];
uniform float sag;
uniform float twist;
uniform float crease;
varying float scuff;
void vertex(){
	local=VERTEX;
	front=step(.5,abs(NORMAL.z));
	outside=step((inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).z,-.75);
	scuff=0.;
	// Same local dent field for bodywork, lamp bezels and optical covers.
	if(dent_count>0 && local.y<1.16 && abs(local.z)>axle+.23){
		float mask=1.-smoothstep(.91,1.20,local.y);
		mask*=max(smoothstep(.65,.75,abs(local.x)),smoothstep(.91,1.09,abs(local.z)));
		if(abs(local.z-axle)<.58 && abs(local.x)>.65)
			mask*=1.-smoothstep(.82,1.,local.y);
		if(UV.y>.624 && UV.y<.735) mask=0.;
		vec3 offset=vec3(0.);
		vec3 fold=vec3(0.);
		float deepest=0.;
		float hit_side=0.;
		for(int i=0;i<6;i++){
			if(i>=dent_count) break;
			vec3 d=(local-dents[i].xyz)/dents[i].w;
			float bend=mask*max(0.,1.-dot(d,d));
			if(bend>deepest){
				deepest=bend;
				scuff=bend*pushes[i].w;
				offset=bend*pushes[i].xyz;
				hit_side=clamp(dents[i].x*3.,-1.,1.);
				float edge=smoothstep(.04,.24,bend)*(1.-smoothstep(.24,.62,bend));
				fold=d*(dot(NORMAL,pushes[i].xyz)/dents[i].w)*(2.*mask+6.*edge*crease);
			}
		}
		float bumper=(1.-smoothstep(.60,.78,local.y))*smoothstep(axle+.23,axle+.52,abs(local.z));
		offset.y-=length(offset)*bumper*(sag+twist*max(0.,local.x*hit_side));
		VERTEX+=offset;
		NORMAL=normalize(NORMAL+fold-NORMAL*dot(NORMAL,fold));
	}
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	// Optical covers share the existing glass surface with the windows.
	bool lamp=local.y<1.16;
	vec2 p=local.xy-vec2(local.x<.06?-.563:.132,1.242);
	float arc=length(p);
	bool screen=front>.5 && local.z<-.2 && !lamp;
	float th=atan(p.y,p.x)-.12;
	float swept=smoothstep(.09,.115,arc)*(1.-smoothstep(.495,.52,arc))
		*smoothstep(-.03,.03,th)*(1.-smoothstep(1.57,1.64,th));
	float sill=1.-smoothstep(1.208,1.31,local.y);
	float edge=screen?1.-.92*swept:.31+.69*sill;
	float across=front>.5?local.x:local.z;
	float noise=texture(grain,vec2(fract(across*.76),.75+.23*fract(local.y*2.1))).r;
	float dirt=edge*(.29+.71*smoothstep(.12,.59,1.-noise))*(.28+.72*grime);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float inside=1.-smoothstep(1.38,1.8,length(VERTEX));
	float grazing=clamp(1.-abs(dot(VIEW,NORMAL)),0.,1.);
	float fresnel=grazing*grazing*(.52+.48*grazing);
	ALBEDO=mix(vec3(.044,.084,.088),vec3(.55,.44,.33),dirt);
	ROUGHNESS=.16+.35*dirt;
	EMISSION=(.52+.46*fresnel)*panorama(r,.057+.21*dirt)*vec3(.82,.96,1.)+dirt*.12;
	float alpha_drop=0.;
	if(max(wetness,soak)>.01 && inside>.4 && screen){
		float at=acos(clamp(1.-th/.81,-1.,1.));
		float since=min(mod(phase-at,TAU),mod(phase+at,TAU))/5.7;
		float age=mix(9.,since,swept*(1.-soak));
		vec3 a=beads(local.xy*46.+vec2(0.,phase*0.),age);
		vec3 b=beads(local.xy*103.+7.,age*1.5);
		vec3 bead=a.z>b.z?a:b;
		vec3 through=mat3(INV_VIEW_MATRIX)*normalize(-VIEW-vec3(bead.xy*1.15,0.));
		float rim=smoothstep(.45,1.,length(bead.xy));
		vec3 wet=panorama(through,.12)*(1.05-.62*rim)+vec3(.35)*(1.-smoothstep(.0,.3,length(bead.xy-vec2(-.3,.38))));
		EMISSION=mix(EMISSION,wet,bead.z);
		alpha_drop=bead.z*.82*max(wetness,soak);
	}
	ALPHA=min(.94,mix(tint_strength+.52*fresnel,.06,inside)+dirt*(.37+wetness*.13));
	ALPHA=max(ALPHA,alpha_drop);
	if(lamp){
		float flutes=sin(local.x*571.)*(1.-smoothstep(.002,.008,fwidth(local.x)));
		float facets=sin(local.y*326.)*(1.-smoothstep(.003,.013,fwidth(local.y)));
		r=normalize(r+mat3(INV_VIEW_MATRIX)*vec3(.088*flutes,.042*facets,0.));
		ALBEDO=vec3(.16,.197,.204)*(.88+.12*flutes);
		ROUGHNESS=.105;
		EMISSION=panorama(r,.032)*(.67+.3*flutes);
		ALPHA=(.255+.24*grazing+flutes*.105)*(1.-scuff);
	}
	if(front>.5 && local.z<-.2 && local.y>banner-.135 && abs(local.x)<.70){
		vec2 q=vec2(.5-local.x/.98,(banner-.012-local.y)/.123);
		float text=q.x>0. && q.x<1. && q.y>0. && q.y<1. ? smoothstep(.25,.7,texture(grain,vec2(.5,.5)+q*vec2(.5,.0625)).r) : 0.;
		ALBEDO=mix(ALBEDO,mix(ink,vec3(.86,.83,.74),text),outside);
		EMISSION=mix(EMISSION*.4,ALBEDO*.12,outside);
		ALPHA=mix(max(ALPHA,.45),.97,outside);
	}
}

// Match the dune visibility on the ground. Leave ambient, lamps and sky
// reflections alone. A custom light function also owns the GGX highlight.
void light(){
	float nl=max(dot(NORMAL,LIGHT),0.);
	vec3 direct=LIGHT_COLOR*(nl*min(ATTENUATION,sun_visibility)/PI);
	DIFFUSE_LIGHT+=direct;
	if(nl>0.){
		vec3 h=normalize(LIGHT+VIEW);
		float nh=clamp(dot(NORMAL,h),0.,1.);
		float nv=max(dot(NORMAL,VIEW),.001);
		float a=max(.025,ROUGHNESS*ROUGHNESS);
		float d=a/(1.+(a*a-1.)*nh*nh);
		float vis=.5/max(.001,mix(2.*nl*nv,nl+nv,a));
		float f=pow(1.-clamp(dot(VIEW,h),0.,1.),5.);
		SPECULAR_LIGHT+=direct*(vis*d*d)*mix(vec3(.04),vec3(1.),f);
	}
}
