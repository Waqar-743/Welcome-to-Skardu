shader_type spatial;
render_mode cull_disabled,unshaded;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D atlas : source_color,filter_linear_mipmap;
uniform vec3 car;
varying vec3 shade;

void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 delta=p-car;
	vec3 eye=normalize(MAIN_CAM_INV_VIEW_MATRIX[3].xyz-p);
	vec3 forward=-normalize(MODEL_MATRIX[2].xyz);
	vec3 right=normalize(cross(vec3(0.,1.,0.),eye));
	float pose=floor(INSTANCE_CUSTOM.x*18.);
	float back=step(dot(eye,forward),.05);
	float h=1.-UV.y;
	float wave=sin(TIME*5.+p.x*.48+p.z*.28);
	float cheer=(1.-smoothstep(16.,39.,length(delta)))*step(pose,14.5);
	VERTEX.x+=h*h*(.012+.066*cheer)*wave;
	VERTEX.y+=h*.054*cheer*abs(wave);
	if(back>.5 && dot(eye,MODEL_MATRIX[0].xyz)>0.) UV.x=1.-UV.x;
	UV=(UV+vec2(mod(pose,6.),floor(pose/6.)+back*3.))/6.;
	float sun=dot(eye,normalize(vec3(-.81,.33,.48)));
	float cloud=max(wetness,snow_cover);
	shade=INSTANCE_CUSTOM.yzw*mix(vec3(.93,.89,.82)+sun*.2,vec3(.68,.73,.79),cloud);
	float stepback=(1.-smoothstep(2.,8.,length(delta)))*step(pose,14.5);
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(right*length(MODEL_MATRIX[0].xyz),0.),vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(eye,0.),vec4(p-forward*.55*stepback,1.));
}
void fragment(){
	vec4 c=texture(atlas,UV);
	ALBEDO=min(vec3(.60),c.rgb*shade);
	ALPHA=c.a;
	ALPHA_SCISSOR_THRESHOLD=.48;
}
