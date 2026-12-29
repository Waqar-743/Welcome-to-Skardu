shader_type spatial;
render_mode cull_disabled,specular_disabled;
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
	// The old mesh encodes dye and rig data in its vertex streams.
	float y=VERTEX.y;
	swatch=vec3(.51,.43,.33);
	if(y<.11) swatch=vec3(.1,.07,.055);
	if(y>.82 && y<1.47) swatch=vec3(.73,.29,.083);
	if(y>1.47 && y<1.65) swatch=vec3(.62,.405,.275);
	if(y>1.65) swatch=vec3(.24,.175,.137);
	if(y>.95 && y<1.08) swatch=vec3(.8,.78,.69);
	if(VERTEX.y>.94 && VERTEX.y<1.44) VERTEX.xz*=1.+.1*snow_cover;
}
void fragment(){
	ALBEDO=min(vec3(.6),swatch*.39*(.8+.32*texture(weave,UV*5.).r));
	ROUGHNESS=.88;
}
