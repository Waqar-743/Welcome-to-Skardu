shader_type spatial;
render_mode cull_disabled,unshaded;
global uniform float wetness;
uniform sampler2D atlas : source_color,filter_linear_mipmap;
uniform vec3 car;
varying float shade;
void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	vec3 delta=p-car;
	float wave=sin(TIME*4.0+p.x);
	float near=1.0-smoothstep(10.0,44.0,length(delta));
	float h=1.0-UV.y;
	VERTEX.x+=h*h*(.012+.025*near)*wave;
	VERTEX.y+=h*.025*near*abs(wave);
	UV.x=(UV.x+floor(INSTANCE_CUSTOM.x*8.0))*.125;
	shade=INSTANCE_CUSTOM.y;
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),vec4(p+normalize(delta+vec3(.001))*.55*(1.-smoothstep(2.,8.,length(delta))),1.));
}
void fragment(){
	vec4 c=texture(atlas,UV);
	ALBEDO=c.rgb*clamp(shade,.72,1.)*(.94-.26*wetness);
	ALPHA=c.a;
	ALPHA_SCISSOR_THRESHOLD=.48;
	ROUGHNESS=.95;
}
