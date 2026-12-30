shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
uniform vec2 spark;
uniform vec4 puff;
uniform float clock;
varying vec4 tint;
varying vec2 tile;
void vertex(){
	vec4 data=INSTANCE_CUSTOM;
	float age=max(0.,clock-abs(data.w));
	float seed=fract(float(INSTANCE_ID)*.618);
	vec3 centre=MODEL_MATRIX[3].xyz;
	vec2 corner=VERTEX.xy;
	tile=vec2(-1.);
	tint=vec4(0.);
	if(data.w<0. && age<puff.x){
		float t=age/puff.x;
		centre.xz+=data.xz*age*(1.-t*.45)+vec2(.75,seed-.5)*age;
		centre.y+=age*puff.z*(.8+seed*.45);
		corner*=puff.y*(.26+t);
		float index=floor(seed*8.);
		tile=(UV+vec2(mod(index,3.),floor(index/3.)))/3.;
		tint=vec4(mix(vec3(.21,.205,.19),vec3(.53,.52,.49),t),puff.w*data.y*(1.-t));
	}else if(data.w>0. && age<spark.x){
		float t=age/spark.x;
		centre+=data.xyz*age-vec3(0.,4.9*age*age,0.);
		vec2 v=(mat3(VIEW_MATRIX)*(data.xyz-vec3(0.,9.8*age,0.))).xy;
		v/=max(.001,length(v));
		corner=(v*corner.x+vec2(-v.y,v.x)*corner.y*.11)*spark.y*(.7+seed);
		tint=vec4(1.8,1.-.67*t,.32-.28*t,1.-t*t);
	}else{
		corner*=0.;
	}
	VERTEX=(VIEW_MATRIX*vec4(centre,1.)).xyz+vec3(corner,0.);
}
void fragment(){
	ALBEDO=tint.rgb;
	if(tile.x>=0.){
		vec3 field=texture(atlas,tile).rgb;
		ALBEDO*=.76+.42*field.g;
		ALPHA=tint.a*field.b;
	}else{
		ALPHA=tint.a*(1.-smoothstep(.1,.5,abs(UV.y-.5)));
	}
}
