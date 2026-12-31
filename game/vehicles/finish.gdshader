shader_type spatial;
render_mode cull_disabled;
#include "res://world/panorama.gdshaderinc"
#include "res://event/crews.gdshaderinc"
uniform sampler2D grain : source_color, filter_linear_mipmap;
global uniform float wetness;
global uniform float snow_cover;
uniform float grime;
uniform vec3 finish_scale = vec3(1.);
uniform float brakes;
uniform bool rubber;
uniform bool empty_seat;
varying vec3 local;
uniform float axle = 1.18;
uniform float rake = .135;
varying float moving;
varying float mirror;
varying float upward;
varying float bonnet;
uniform vec4 instruments;
uniform float sweep;
uniform bool sloped;
uniform vec3 accent;
uniform vec3 second;
uniform vec2 name_cell;
uniform vec3 name_ink;
varying vec3 facing;
varying float wheel_y;
uniform int dent_count = 0;
uniform vec4 dents[6];
uniform vec4 pushes[6];
uniform float sag;
uniform float twist;
uniform float crease;
varying float scuff;
uniform float scratch_strength;
uniform float sun_visibility = 1.;
varying vec3 sun_f0;
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
void vertex(){
	local=VERTEX;
	facing=NORMAL;
	wheel_y=0.;
	scuff=0.;
	// Same local dent field for bodywork, lamp bezels and optical covers.
	if(dent_count>0 && UV.x<1.5 && local.y<1.20 &&
			(abs(local.x)>.65 || abs(local.z)>.91)){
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
	if(rubber){
		// Resolve the contact patch in the world up direction after wheel spin.
		vec3 up=normalize(vec3(MODEL_MATRIX[0].y,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y));
		wheel_y=dot(VERTEX,up);
		float load_patch=1.-smoothstep(-.38,-.245,wheel_y);
		VERTEX.x*=1.+.095*load_patch;
		VERTEX+=up*max(0.,-.387-wheel_y)*.79;
	}
	moving=step(1.5,UV.x);
	mirror=step(7.5,UV.x);
	upward=max(0.,NORMAL.y);
	bonnet=rubber?0.:smoothstep(.55,.85,NORMAL.y)*(1.-smoothstep(-.8,-.72,VERTEX.z))*smoothstep(.75,.85,VERTEX.y);
	if(UV.x>1.5){
		float tag=round(UV.x);
		vec2 pivot=vec2(.39,1.08);
		float a=-instruments.x;
		if(tag==2.) a*=1.-smoothstep(.005,.19,VERTEX.z);   // the sleeve bends between glove and elbow
		if(tag==3. || tag==4.){
			pivot=vec2(tag==3.?.292:.49,1.198);
			a=2.28-4.56*(tag==3.?instruments.y:instruments.z);
		}
		if(tag==5.){
			VERTEX.x+=.029*floor((instruments.w-1.)*.5);
			VERTEX.z+=.035*mod(instruments.w,2.);
			a=0.;
		}
		if(tag==8.) a=0.;
		if(tag==6. || tag==7.){pivot=vec2(tag==6.?-.563:.132,1.242); a=sweep;}
		VERTEX.xy=pivot+turn(a)*(VERTEX.xy-pivot);
		NORMAL.xy=turn(a)*NORMAL.xy;
		if(tag==6. || tag==7.) VERTEX.z+=(sloped?-.269:-.064)+(VERTEX.y-1.203)*rake;
		if(empty_seat && tag==2. && UV.y>1.1) VERTEX=vec3(.39,1.08,-.112);
		UV.x=.5;
	}
}
// Lower 24% of wear.jpg, below the labels. Explicit gradients avoid mip seams.
vec3 grain_at(vec2 p){
	vec2 uv=p*vec2(.8,3.33);
	return textureGrad(grain,vec2(0.,.745)+fract(uv)*vec2(1.,.24),
		dFdx(uv)*vec2(1.,.24),dFdy(uv)*vec2(1.,.24)).rgb;
}
vec3 rain_drops(vec2 coord){
	vec2 cell=floor(coord);
	vec3 q=fract(cell.xyx*vec3(.1031,.103,.0973));
	q+=dot(q,q.yzx+33.33);
	vec2 rnd=fract((q.xx+q.yz)*q.zy);
	vec2 v=fract(coord)-.5-(rnd-.5)*.5;
	float r=.038+.19*rnd.x*rnd.x;
	v.y*=.83;
	float cover=(1.-smoothstep(r*.61,r,length(v)))*smoothstep(.23,.44,rnd.y);
	return vec3(v*cover/r,cover);
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	// V = 1 + finish ID on cast and stamped parts. Decals and controls keep
	// their original atlas coordinates and UV.x animation groups.
	float kind=max(0.,round(UV.y-1.));
	bool label=UV.y<.735;
	bool crew=label && UV.y>.624;
	bool steel=kind==2. || kind==3. || kind==4. || kind==12.;
	bool paint=kind==1.;
	bool tyre=kind==5. || kind==11.;
	bool lens=kind==8. || kind==9. || kind==10. || kind==14.;
	bool inside=moving>.5 || (local.y>.82 && abs(local.x)<.65 && abs(local.z)<.62);
	float ao=.26+.74*COLOR.a;
	vec3 tint=COLOR.rgb;
	float x=abs(local.x);
	float y=local.y;
	float z=local.z;
	vec2 plane=upward>.63?local.xz:local.zy+vec2(.54,.53)*local.x;
	if(abs(facing.z)>.63) plane=local.xy;
	if(rubber) plane=local.zy+vec2(.54,.53)*local.x;
	vec3 grain_sample=grain_at(plane);
	float grit=grain_sample.r;
	float scratches=grain_at(plane*vec2(.34,2.65)+vec2(.23,.17)).r;
	float film=clamp((.94-grit)*2.9,0.,1.);
	float width=max(.0015,fwidth(plane.x)+fwidth(plane.y));
	float near_detail=1.-smoothstep(.004,.014,width);
	float side=smoothstep(.56,.76,x);
	float arch=length(vec2(abs(z)-axle,y-.39));
	float caster=z-sign(z)*axle;
	float fan=(1.-smoothstep(.06,.47,abs(caster-.61-(y-.58)*.69)))*side;
	float tail=smoothstep(axle+.51,axle+.72,z);
	float low=1.-smoothstep(.34,.98,y);
	float build=.21+.79*grime;
	float deposit=low*.65+fan*.57+tail*.33+upward*.21+.45*(1.-ao);
	float streak=smoothstep(.13,.37,.87-scratches);
	float dirt=clamp(build*(.11+deposit)*(.42+film*.83+.44*streak),0.,.91);
	float wipe=length(vec2((z-(sloped?.174:.309))*4.2,(y-(sloped?1.087:.876))*8.));
	dirt*=1.-.85*side*(1.-smoothstep(.35,1.,wipe));
	if(rubber){
		ao*=1.-smoothstep(.12,.41,wheel_y)*.49;
		dirt=clamp((.25+grime*.54)*(film+.42)+(1.-ao)*.28,0.,.78);
		if(kind==5.) dirt*=.61;
		if(kind==11.) dirt*=.36;
		if(kind==12.) dirt*=.73;
	}
	if(inside) dirt*=.08;
	if(label){
		if(crew){
			// Flank winding differs between models. Leave the inside blank.
			bool inward=abs(facing.x)>.5 ? facing.x*local.x<0. : facing.z<0.;
			tint=crew_strip(UV,inward==FRONT_FACING ? 0. : crew_row);
		}else{
			tint=texture(grain,UV).rgb;
		}
		// A two-sided transfer is flush with the body. Its back face sees
		// almost no sky, so never use that visibility to black out the ink.
		ao=max(ao,crew?.97:.84);
		dirt*=crew?.18:.6;
		if(!crew && side>.5) tint*=.82+.13*grit-.12*film;
		if(inside) dirt=0.;
	}
	float chips=0.;
	if(paint){
		// Occluded returns retain dust even when the exposed panels wash clean.
		float seam=1.-smoothstep(.48,.94,ao);
		float lip=1.-smoothstep(.008,.049,abs(arch-.525));
		dirt=clamp(finish_scale.z*(dirt+(.15+.36*grime)*(seam+.6*lip*side+.38*fan)),0.,.95);
		float exposed=max(smoothstep(axle+.32,axle+.65,-z),side*max(lip,low));
		chips=clamp(finish_scale.y*exposed*near_detail*(1.-smoothstep(.08,.53,grain_sample.g)),0.,1.);
		float w=fwidth(z)+fwidth(y)+.001;
		vec3 dressed=tint;
		if(name_cell.x>.4 && facing.x*sign(local.x)>.55 && y>.4 && x>.70){
			float d=z+.62*(y-.8);
			#define BAND(a,b) (smoothstep(a-w,a+w,d)*(1.-smoothstep(b-w,b+w,d)))
			dressed=mix(dressed,accent,BAND(.235,.40));
			dressed=mix(dressed,second,BAND(.435,.50));
			dressed=mix(dressed,accent,BAND(-.59,-.49));
			dressed=mix(dressed,second,1.-smoothstep(.70-w,.70+w,y));
			vec2 centre=sloped?vec2(axle+.02,1.092):vec2(axle+.22,1.137);
			vec2 q=vec2((centre.x-z)*sign(local.x)/.58+.5,.5-(y-centre.y)/(sloped?.145:.104));
			if(all(greaterThan(q,vec2(0.))) && all(lessThan(q,vec2(1.))))
				dressed=mix(dressed,name_ink,smoothstep(.25,.75,textureLod(grain,name_cell+q*vec2(.25,.0625),log2(max(1.,w*420.))).r));
		} else if(name_cell.x>.4 && facing.y>.45 && y>.9 && (z<-.64 || y>1.8)){
			float e=fwidth(x)+.0015;
			dressed=mix(dressed,accent,smoothstep(.05-e,.05+e,x)*(1.-smoothstep(.20-e,.20+e,x)));
			dressed=mix(dressed,second,smoothstep(.222-e,.222+e,x)*(1.-smoothstep(.243-e,.243+e,x)));
		}
		tint=mix(dressed,tint,smoothstep(.31,.52,.88-grit)*.65);
		float fade=upward*smoothstep(.87,1.26,y);
		tint=mix(tint,vec3(.48,.451,.385),.045+.09*fade)*(.79+.16*grit);
		tint=mix(tint,mix(vec3(.062,.053,.048),vec3(.44,.409,.35),smoothstep(.72,.99,chips)),chips);
		// Subtle shallow pressings break up the reflection on broad panels.
		vec2 wave=sin(plane*vec2(17.,23.)+plane.yx*5.)*.011+(.8-grit)*vec2(.021,.027);
		wave+=vec2(grain_sample.b-.55,grit-.72)*.067*near_detail;
		if(bonnet>.01){
			float rib=(x-.27)/.045;
			wave.x+=sign(local.x)*rib*exp(-rib*rib)*.36*bonnet;
		}
		vec3 ripple=upward>.63?vec3(wave.x,0.,wave.y):vec3(wave.x,wave.y,wave.x);
		if(abs(facing.x)>.75) ripple.y+=.018*sin(23.*y+z*.8);
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*ripple);
	}
	float snow=0.;
	float beads=0.;
	if(!inside && !label){
		if(wetness>.01){
			if(paint || steel || lens){
				float runs=grain_at(plane.yx*vec2(.41,6.)).r;
				vec3 drop=rain_drops(plane*57.)*near_detail;
				beads=drop.z;
				NORMAL=normalize(NORMAL+vec3(drop.xy*.64+vec2((runs-.8)*.072,0.),0.));
				tint*=.72+.12*runs-.15*beads-.13*smoothstep(.18,.43,.84-runs);
				dirt*=.28+.72*low;
			}
		}
		if(snow_cover>.01){
			float packed_arch=(1.-smoothstep(.028,.105,abs(arch-.493)))*side;
			float bumper=smoothstep(axle+.45,axle+.7,abs(z))*(1.-smoothstep(.077,.143,abs(y-.57)));
			float settle=packed_arch*.68+bumper*.49+upward*.53;
			if(kind==13.) settle=.93;
			if(rubber) settle=tyre?(.42+(1.-ao)*.5):.2;
			snow=smoothstep(.51,.88,settle+film*.45-.085);
		}
	}
	float rough=paint?.265+.085*film+.21*chips:(steel?.4:(tyre?.89:.69));
	float coat=paint?.31*finish_scale.x*(1.-chips):(steel?.18:.024);
	float metal=0.;
	if(steel){
		metal=kind==4.?.85:.52;
		if(kind==4.) {rough=.285+.09*film;coat=.415;}
		if(kind==3.) {rough=.46;coat=.21;}
		if(kind==12.) {rough=.38;coat=.27;metal=.3;tint*=1.39;}
		tint*=.63+.34*grit;
	}
	if(kind==7.) {rough=.92;coat=.004;}
	if(tyre){
		coat=.018;
		tint+=vec3(.034,.032,.029)*grit;
		if(kind==11.){
			float shoulder=rubber?abs(local.x):abs(local.z-(axle<1.12?1.858:2.04));
			tint+=vec3(.108,.079,.051)*(.32+film)*smoothstep(.075,.136,shoulder);
		}
		if(kind==5.){
			vec2 wheel= rubber ? local.yz : local.xy-vec2(.139,1.062);
			float radius=length(wheel);
			float e=fwidth(radius);
			float bead=1.-smoothstep(.001,.002+e,abs(radius-.24));
			float ring=1.-smoothstep(.001,.003+e,abs(radius-.309));
			float ridge=smoothstep(.254,.261,radius)*(1.-smoothstep(.282,.29,radius));
			tint+=vec3(.052,.049,.046)*(bead+ring+.44*ridge);
		}
	}
	if(lens){
		rough=.17;
		coat=.3;
		dirt*=.33;
		if(kind==9.) tint=vec3(.39,.008,.004);
		if(kind==10.) tint=vec3(.64,.129,.008);
		if(kind==14.) tint=vec3(.48,.426,.337);
		float flute=.88+.12*cos(local.x*508.)*near_detail;
		float prism=.91+.09*sin(y*410.)*near_detail;
		tint*=flute*prism;
		if(kind==8.){
			float glint=abs(dot(NORMAL,VIEW));
			tint*=.44+.76*smoothstep(.62,.98,glint)+.27*flute;
			coat=.51;
		}
		if(z>1.){
			// The stepped lens refracts a small circular reflector set behind it.
			float compact=1.-step(1.12,axle);
			float centre=mix(axle<1.3?.724:.76,.53,compact);
			vec2 cell=vec2(x-centre,y-mix(.784,.536,compact));
			if(compact>.5) cell.x-=round(cell.x/.109)*.109;
			else cell.y-=round(cell.y/.087)*.087;
			float bowl=length((cell+VIEW.xy*.011)*vec2(14.,22.));
			tint*=.54+.63*(1.-smoothstep(.35,1.,bowl))+.26*smoothstep(.65,.93,bowl);
		}
	}
	if(label){rough=.48;coat=.045;}
	if(!inside && !label){
		rough=mix(rough,max(.14,rough*.51),wetness);
		coat+=wetness*(paint?.12:.06);
	}
	vec3 soil=mix(vec3(.355,.267,.185),vec3(.148,.096,.065),wetness)*(.52+.58*grit);
	if(rubber) soil*=.74;
	float cover=max(dirt,snow);
	if((paint || steel) && scuff>0.){
		tint*=1.-scuff;
		rough=mix(rough,.97,scuff);
		coat*=1.-scuff;
		// Dragged paint exposes short streaks of bright steel in the crease.
		float rake_line=plane.y+.13*plane.x+.006*grit;
		float cuts=smoothstep(.64,.96,sin(rake_line*328.+1.9*scratches));
		float bare=smoothstep(.05,.31,scuff)*smoothstep(.32,.68,scratches);
		bare*=cuts*scratch_strength*near_detail;
		tint=mix(tint,vec3(.59,.57,.52)*(.72+.4*grit),bare);
		rough=mix(rough,.38,bare);
		metal=mix(metal,.76,bare);
		coat+=bare*.22;
		dirt*=1.-bare;
		cover=max(dirt,snow);
	}
	ALBEDO=mix(mix(tint,soil,dirt),vec3(.69,.756,.8)*(.77+.23*grit),snow)*ao;
	ROUGHNESS=mix(rough,.86-wetness*.23,cover);
	SPECULAR=mix(paint?.54:(steel?.46:.21),.12,cover);
	METALLIC=metal*(1.-cover);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float fresnel=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
	vec3 sky=panorama(r,paint?.105+.47*cover:ROUGHNESS*.77);
	float reflection=paint?.31+2.55*fresnel:.48+2.65*fresnel;
	EMISSION=sky*coat*reflection*(1.-cover)*ao*ao;
	// Warm bounce off the desert keeps the shaded sidewalls and steel dish
	// distinct, without filling the dark stamped returns between the spokes.
	float bounce=tyre?.66:(kind==12.?.52:(steel?.34:(paint?.27:.23)));
	EMISSION+=mix(tint,soil,dirt)*vec3(1.08,1.,.88)*ao*(.48*moving+(label?(crew?.62:.23):bounce))*(1.-snow);
	EMISSION+=vec3(.19,.21,.23)*beads*(1.-cover);
	if(rubber && kind==3.) EMISSION+=vec3(.085,.078,.068)*ao;
	if(lens){
		float face=pow(abs(dot(NORMAL,VIEW)),3.);
		if(kind==9.) EMISSION+=vec3(1.,.029,.009)*(.041+brakes*(.057+.32*face)*(.52+tint.r))*(1.-snow);
		if(kind==8.) EMISSION+=vec3(1.,.82,.53)*max(wetness,snow_cover)*(.46+.57*face);
	}
	if(mirror>.5){
		vec3 back=mat3(MODEL_MATRIX)*vec3(.475,-.335,.92);
		vec3 ray=normalize(r+back*.61);
		ALBEDO=vec3(.014,.018,.023);
		EMISSION=panorama(ray,.015)*vec3(.51,.61,.66);
		ROUGHNESS=1.;
	}
	sun_f0=mix(vec3(.16*SPECULAR*SPECULAR),ALBEDO,METALLIC);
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
		SPECULAR_LIGHT+=direct*(vis*d*d)*mix(sun_f0,vec3(1.),f);
	}
}
