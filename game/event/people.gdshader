shader_type spatial;
render_mode cull_disabled;
uniform vec3 car;
varying vec3 swatch;
global uniform float snow_cover;
uniform sampler2D weave : repeat_enable;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 delta=p-car;
	float near=1.-smoothstep(12.,45.,length(delta));
	float w=sin(TIME*5.+p.x);
	float h=smoothstep(.5,1.6,VERTEX.y);
	if(VERTEX.y>1.48){
		float a=.18*sin(TIME+p.z)+.28*near;
		VERTEX.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xz;
	}
	if(abs(VERTEX.x)>.215 && VERTEX.y<1.38 && VERTEX.y>.68){
		vec2 arm=VERTEX.yz-vec2(1.37,0.);
		float a=VERTEX.x>0. ? .2+near*(2.4+.32*w) : .12;
		VERTEX.yz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*arm+vec2(1.37,0.);
	}
	VERTEX.x+=h*.024*w;
	VERTEX.z+=.6*(1.-smoothstep(3.,8.,length(delta)));
	swatch=COLOR.rgb;
	if(max(swatch.r,max(swatch.g,swatch.b))<.08 || swatch.r>.98) swatch=INSTANCE_CUSTOM.rgb;
	if(VERTEX.y>1.49 && VERTEX.y<1.64) swatch=mix(swatch,vec3(.56,.32,.2),.5);
	if(VERTEX.y>.94 && VERTEX.y<1.44) VERTEX.xz*=1.+.1*snow_cover;
}
void fragment(){
	ALBEDO=swatch*.5*(.8+.32*texture(weave,UV*5.).r);
	ROUGHNESS=.88;
}
