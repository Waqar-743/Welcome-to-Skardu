shader_type spatial;
render_mode cull_disabled,specular_disabled;
uniform sampler2D enamel : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable,filter_linear_mipmap;
varying vec3 loc;
varying flat float truck;
void vertex(){
	loc=VERTEX;
	truck=INSTANCE_CUSTOM.r;
}
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 paint=COLOR.rgb*1.25;
	if(truck>.5){
		if(UV.x>=0.) paint=texture(enamel,UV).rgb;
		else if(loc.y>1.42 && loc.z>-.97 && abs(loc.x)>1.08){
			vec2 tile=vec2(fract((loc.z+1.)*1.45),clamp((loc.y-1.42)*.43,.0,1.));
			paint=mix(paint,texture(enamel,tile*vec2(.5,.5)).rgb,.72);
		}
	}
	paint*=.66+.19*texture(wear,loc.xy+loc.z*.3).r;
	ALBEDO=min(vec3(.6),paint);
	EMISSION=paint*.06;
	ROUGHNESS=.64;
}
