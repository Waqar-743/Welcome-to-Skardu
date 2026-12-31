// The body bake maps both flanks, the seat back and the rear to the same
// 768 x 96 rectangle at (0,640) in wear.jpg. Row zero is an empty plate.
uniform sampler2D crews : source_color, filter_linear_mipmap, repeat_disable;
uniform float crew_row = 0.;

vec3 crew_strip(vec2 uv,float row){
	vec2 p=uv*1024.+vec2(0.,row*128.+16.-640.);
	vec2 dx=dFdx(p), dy=dFdy(p);
	float mip=.5*log2(max(1.,max(dot(dx,dx),dot(dy,dy))));
	// Stay within the row's padding. Fade subpixel type into dark enamel.
	vec3 ink=textureLod(crews,p/vec2(768.,896.),min(mip,4.)).rgb;
	return mix(ink,vec3(.008,.013,.019),smoothstep(4.,6.,mip));
}
