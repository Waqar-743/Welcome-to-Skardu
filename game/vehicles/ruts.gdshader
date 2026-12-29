shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
global uniform float snow_cover;
global uniform float wetness;
void fragment(){
	float y=UV.y;
	float variation=sin(2.42*y)+.46*sin(7.9*y+UV.x)+.29*sin(21.3*y);
	float x=abs(UV.x+.047*variation);
	float inner=1.-smoothstep(.32,.85,x);
	float shoulder=1.-smoothstep(.02,.26,abs(x-.76));
	float tread=sin(39.*y+3.*variation+4.*x)*(1.-smoothstep(.035,.14,fwidth(y)));
	vec3 base=mix(vec3(.35,.278,.2),vec3(.22,.19,.17),wetness);
	base=mix(base,vec3(.48,.49,.5),snow_cover);
	vec3 lip=mix(vec3(.86,.73,.53),vec3(.94),snow_cover);
	ALBEDO=mix(base,lip,shoulder);
	ALPHA=COLOR.a*(inner*(.22+.019*tread)+shoulder*.13)*(.82+.16*variation)*(1.-smoothstep(.8,1.,x));
}
