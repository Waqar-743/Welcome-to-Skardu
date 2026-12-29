shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D signs : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D weave : repeat_enable,filter_linear_mipmap;
uniform float rain;
uniform float seconds;
varying flat float kind;

void vertex(){
	kind=round(UV2.x);
	if(kind==23. && rain<.5) VERTEX.y-=12.;
	if(kind>=10. && kind<=21.) VERTEX.xz+=vec2(.08,.12)*UV.x*sin(TIME*6.+VERTEX.x*4.+VERTEX.y*2.);
	if(kind>0. && kind<10.) VERTEX.z+=.03*sin(3.14159*UV.x)*sin(TIME*3.+VERTEX.x*3.);
}

float digit(vec2 p,int n){
	// Seven segment display. Bits from the top, clockwise, then the centre.
	int seg[10]=int[10](63,6,91,79,102,109,125,7,127,111);
	vec2 original=p;
	p=abs(p-vec2(.5));
	float a=abs(p.x-.32);
	float b=min(p.y,abs(p.y-.40));
	int k=(original.y<.5)?(original.x<.5?5:1):(original.x<.5?4:2);
	if(b<a) k=p.y<.2?6:(original.y<.5?0:3);
	return ((seg[n] & (1<<k))!=0 && min(a,b)<.055 && p.x<.37 && p.y<.445)?1.:0.;
}
void fragment(){
	vec3 col=COLOR.rgb;
	vec2 f=UV*.985+.0075;
	if(kind>0. && kind<=19. && !FRONT_FACING) f.x=1.-f.x;
	if(kind>0. && kind<10.) col=texture(signs,vec2(f.x,(f.y+kind-1.)/12.)).rgb;
	if(kind>=10. && kind<=21.){
		float tile=kind-10.;
		col=texture(signs,(vec2(mod(tile,4.),9.+floor(tile/4.))+f)/vec2(4.,12.)).rgb;
	}
	if(kind==24. || kind==25.){
		vec2 cloth=vec2(.014+.965*f.x,(.013+f.y*.11+COLOR.r)/12.);
		col=texture(signs,cloth).rgb;
	}
	if(kind==22.){
		int i=int(min(7.,floor(UV.x*8.)));
		vec2 p=vec2(fract(UV.x*8.),UV.y);
		int t=int(round(seconds*100.));
		int vals[8]=int[8](t/60000%10,t/6000%10,0,t/1000%6,t/100%10,0,t/10%10,t%10);
		float on=digit(p,vals[i]);
		if(i==2 || i==5) on=length(vec2((p.x-.5)*.5,abs(p.y-.5)-.2))<.068 && (i==2 || p.y>.5)?1.:0.;
		EMISSION=vec3(1.,.25,.035)*on*2.;
		col=vec3(.015);
	}
	if(!FRONT_FACING) NORMAL=-NORMAL;
	ALBEDO=min(vec3(.60),col*(.39+.17*texture(weave,UV*3.).r));
	if(kind>0. && kind<=21.) EMISSION=col*.18;
	ROUGHNESS=.96;
}
