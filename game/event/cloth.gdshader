shader_type spatial;
render_mode cull_disabled,shadows_disabled;
uniform sampler2D gate : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D tea : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D wool : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D weave : repeat_enable,filter_linear_mipmap;
uniform float rain;
void vertex(){
	if(UV2.x>4.5 && rain<.5) VERTEX.y-=9.;
	if(UV2.x>3.5 && UV2.x<4.5) VERTEX.z+=UV.x*.12*sin(TIME*6.+VERTEX.x*4.+VERTEX.y*2.);
}
void fragment(){
	vec3 col=COLOR.rgb;
	if(UV2.x>.5 && UV2.x<1.5) col=texture(gate,UV).rgb;
	if(UV2.x>1.5 && UV2.x<2.5) col=texture(tea,UV).rgb;
	if(UV2.x>2.5 && UV2.x<3.5) col=texture(wool,UV).rgb;
	ALBEDO=col*(.53+.16*texture(weave,UV*3.).r);
	ROUGHNESS=.89;
}
