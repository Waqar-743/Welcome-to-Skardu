shader_type spatial;
render_mode blend_mix,cull_disabled,depth_draw_never,unshaded;
uniform float clock;
uniform vec3 powder;
uniform float rain;
uniform sampler2D grain : filter_linear_mipmap;
varying vec4 tint;
varying vec2 seed;
void vertex(){
	float t=max(clock-INSTANCE_CUSTOM.x,0.);
	float energy=INSTANCE_CUSTOM.y;
	float life=mix(1.44,1.05,rain);
	vec3 drift=vec3(INSTANCE_CUSTOM.z,2.12+rain,INSTANCE_CUSTOM.w)*t;
	drift+=vec3(.64,-.47-rain*1.74,-.28)*t*t;
	vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+drift,1.)).xyz;
	float width=(.54+3.67*t)*(.81+min(1.4,energy)*.37);
	float opacity=(1.-smoothstep(.32,life,t))*smoothstep(2.7,4.2,-center.z);
	center.y+=width*.24;
	if(opacity<.005 || energy<=0.) width=0.;
	seed=vec2(INSTANCE_CUSTOM.x*.77,t*.14);
	tint=vec4(powder,.48*energy*opacity);
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*width,0.),1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float noise=texture(grain,vec2(fract(seed.x+UV.x*.27),.66+fract(seed.y+UV.y*.59)*.33)).r;
	float falloff=1.-smoothstep(.04,1.,dot(p,p)+.74*(noise-.812));
	ALBEDO=tint.rgb*(1.14-.28*UV.y+.16*(noise-.82));
	ALPHA=tint.a*falloff*(1.-smoothstep(.55,1.,dot(p,p)))*clamp(2.-1.51*noise,.25,1.);
}
