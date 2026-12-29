shader_type spatial;
render_mode blend_mix,cull_disabled,depth_draw_never;
uniform float clock;
uniform vec3 powder;
uniform float rain;
varying vec4 tint;
void vertex(){
	float t=clamp(clock-INSTANCE_CUSTOM.x,0.,1.6);
	float energy=INSTANCE_CUSTOM.y;
	vec3 drift=vec3(INSTANCE_CUSTOM.z,1.45+rain,INSTANCE_CUSTOM.w)*t;
	drift+=vec3(.64,-.38-rain*2.8,-.28)*t*t;
	vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz+drift,1.)).xyz;
	float width=(.85+3.4*t)*(.72+energy*.45);
	float opacity=(1.-smoothstep(.05,1.6,t))*smoothstep(.6,3.,-center.z);
	tint=vec4(powder,.35*energy*opacity);
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*width,0.),1.);
}
void fragment(){
	vec2 p=UV*2.-1.;
	float edge=dot(p,p);
	float wisps=.83+.1*sin(p.y*12.+p.x*3.)+.07*cos(p.x*22.+p.y*17.);
	ALBEDO=tint.rgb;
	ROUGHNESS=1.;
	ALPHA=tint.a*pow(max(0.,1.-edge),2.)*wisps;
}
