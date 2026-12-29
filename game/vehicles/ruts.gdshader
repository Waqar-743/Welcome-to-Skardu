shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
global uniform float snow_cover;
global uniform float wetness;
void fragment(){
	float x=abs(UV.x);
	float inner=1.-smoothstep(.52,.83,x);
	float shoulder=1.-smoothstep(.10,.22,abs(x-.77));
	float tooth=abs(fract(UV.y*6.8+x*.36)-.5);
	float cleat=1.-smoothstep(.09,.18+fwidth(UV.y)*3.,tooth);
	vec3 base=mix(vec3(.22,.155,.101),vec3(.175,.157,.144),wetness);
	base=mix(base,vec3(.46,.52,.6),snow_cover);
	vec3 lip=mix(vec3(.86,.73,.53),vec3(.91,.94,1.),snow_cover);
	ALBEDO=mix(base*(1.-cleat*.41),lip,shoulder);
	ALPHA=COLOR.a*(inner*(.29+.21*cleat)+shoulder*.26)*(1.-smoothstep(.84,1.,x));
}
