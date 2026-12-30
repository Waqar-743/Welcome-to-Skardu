shader_type spatial;
render_mode cull_disabled;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D grain : source_color, filter_linear_mipmap;
uniform float brakes;
uniform bool rubber;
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
uniform vec3 body = vec3(0.);      // paint colour that carries the livery, black for none
uniform vec3 accent;
uniform vec3 second;
uniform vec2 name_cell;
uniform vec3 name_ink;
varying vec3 facing;
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
void vertex(){
	local=VERTEX;
	facing=NORMAL;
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
		if(tag==6. || tag==7.){pivot=vec2(tag==6.?-.526:.144,1.24); a=sweep;}
		VERTEX.xy=pivot+turn(a)*(VERTEX.xy-pivot);
		NORMAL.xy=turn(a)*NORMAL.xy;
		if(tag==6. || tag==7.) VERTEX.z=(sloped?-.872:-.668)+(VERTEX.y-1.203)*rake;
		UV.x=.5;
	}
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	float label=1.-step(.64,UV.y);
	vec2 plane=upward>.63?local.xz:local.zy+vec2(.54,.53)*local.x;
	float grain_value=texture(grain,vec2(fract(plane.x*.66),.66+fract(plane.y*1.93)*.33)).r;
	float caster=local.z+(local.z<0.?axle:-axle);
	float fan=(1.-smoothstep(.05,.4,abs(caster-.64-(local.y-.65)*.54)))*smoothstep(.68,.87,abs(local.x));
	float mud=smoothstep(.18,.89,1.14-local.y+fan*.39+(.76-grain_value)*.73);
	float dirt=(1.-label)*(rubber?.3:mud);
	vec3 paint=mix(COLOR.rgb,texture(grain,UV).rgb,label);
	if(body.r>0. && label<.5 && moving<.5){
		float same=step(.9985,dot(normalize(COLOR.rgb+1e-4),normalize(body)));
		float w=fwidth(local.z)+fwidth(local.y)+.002;
		vec3 dressed=paint;
		if(facing.x*sign(local.x)>.55 && local.y>.4 && abs(local.x)>.70){
			// Raked bands ahead of the rear wheel and a coloured sill.
			float d=local.z+.62*(local.y-.8);
			#define BAND(a,b) (smoothstep(a-w,a+w,d)*(1.-smoothstep(b-w,b+w,d)))
			dressed=mix(dressed,accent,BAND(.235,.40));
			dressed=mix(dressed,second,BAND(.435,.50));
			dressed=mix(dressed,accent,BAND(-.59,-.49));
			dressed=mix(dressed,second,1.-smoothstep(.70-w,.70+w,local.y));
			vec2 q=vec2((axle+.02-local.z)*sign(local.x)/.58+.5,.5-(local.y-1.092)/.145);
			if(all(greaterThan(q,vec2(0.))) && all(lessThan(q,vec2(1.))))
				dressed=mix(dressed,name_ink,smoothstep(.25,.75,textureLod(grain,name_cell+q*vec2(.25,.0625),log2(max(1.,w*420.))).r));
		} else if(facing.y>.45 && local.y>.9 && (local.z<-.64 || local.y>1.8)){
			float x=abs(local.x);
			float e=fwidth(x)+.0015;
			dressed=mix(dressed,accent,smoothstep(.05-e,.05+e,x)*(1.-smoothstep(.20-e,.20+e,x)));
			dressed=mix(dressed,second,smoothstep(.222-e,.222+e,x)*(1.-smoothstep(.243-e,.243+e,x)));
		}
		paint=mix(paint,dressed*(.86+.2*grain_value),same);
	}
	paint=mix(paint,vec3(.66,.57,.45),.063*upward*(1.-label));
	float chip=smoothstep(.05,.37,.61-grain_value)*smoothstep(.73,.89,abs(local.x))*(1.-label);
	ALBEDO=mix(paint,vec3(.41,.32,.236)*grain_value,dirt*.55+chip*.29);
	// Powder caught in panel edges and scratches.
	float edge_wear=smoothstep(.74,.86,abs(local.x))*smoothstep(.87,.975,grain_value);
	ALBEDO+=vec3(.066,.055,.038)*edge_wear*(1.-label)*(.16+.84*mud);
	// Pressed ribs, shut lines and settled dust give the bonnet a shape from the driver's side.
	if(bonnet>.01){
		float x=abs(local.x);
		float rib=(x-.27)/.045;
		float press=exp(-rib*rib);
		NORMAL=normalize(NORMAL+(VIEW_MATRIX*MODEL_MATRIX*vec4(sign(local.x)*rib*press*.55,0.,0.,0.)).xyz*bonnet);
		float line=1.-smoothstep(.004,.004+max(.003,1.5*fwidth(x)),abs(x-.565));
		float film=.30+.55*smoothstep(.60,.95,1.6-1.05*grain_value);
		ALBEDO=mix(ALBEDO,ALBEDO*(.60-.12*press)*(1.-.75*line)+vec3(.045,.036,.026),bonnet);
		ALBEDO=mix(ALBEDO,vec3(.40,.32,.235),bonnet*.42*film);
		dirt=mix(dirt,.62+.38*film,bonnet);
	}
	ROUGHNESS=.39+.54*dirt+.23*moving;
	SPECULAR=mix(.29,.053,moving);
	// The lining under the roof is in shade.
	if(!rubber && facing.y<-.5 && local.y>1.6){ALBEDO*=.45;paint*=.35;}
	if(rubber) ALBEDO+=vec3(.034,.029,.026);
	vec3 r=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float fresnel=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
	EMISSION=panorama(r,ROUGHNESS)*(.075+.29*fresnel)*(1.-dirt)*(1.-label);
	EMISSION+=paint*(.14*(1.-.7*bonnet)+.56*moving+.32*label);
	if(mirror>.5){
		// In a planar mirror the stationary world turns with the car.
		vec3 back=mat3(MODEL_MATRIX)*vec3(.475,-.335,.92);
		vec3 ray=normalize(r+back*.61);
		ALBEDO=vec3(.014,.018,.023);
		EMISSION=panorama(ray,.015)*vec3(.51,.61,.66);
		ROUGHNESS=1.;
	}
	if(COLOR.r>.695 && COLOR.g<.01) EMISSION+=vec3(1.,.038,.008)*brakes;
}
