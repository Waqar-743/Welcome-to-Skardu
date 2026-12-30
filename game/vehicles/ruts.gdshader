shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
global uniform float snow_cover;
global uniform float wetness;
uniform float clock;
uniform float oldest;
varying float age;
varying float strength;
varying float across;

void vertex(){
	age = max(0.,clock-UV2.x);
	across = UV2.y;
	strength = smoothstep(0.,1.7,UV.y-oldest)*(1.-smoothstep(2.,8.,age));
}

void fragment(){
	// UV.y is distance travelled, not time: the blocks stay in the sand.
	float y=UV.y;
	float wear = sin(3.8*y)+.54*sin(9.1*y+UV.x)+.42*sin(25.7*y);
	float sx=UV.x+.046*wear;
	float x=abs(sx);
	float aa=min(.18,fwidth(sx));
	float fresh=1.-smoothstep(.3,2.,age);
	float softness=.054+aa+.075*(1.-fresh);
	float floor_mask=1.-smoothstep(.54-softness,.59+softness,x);
	float flank=1.-smoothstep(.0,.18+softness,abs(x-.62));
	float lip=1.-smoothstep(.0,.115+softness,abs(x-.785));
	// Opposing faces of the berm and the compressed tyre wall.
	float sun=sign(sx)*across;
	float relief=(lip-flank)*sun;
	float pitch=y*6.25-x*.51+step(0.,sx)*.46;
	float edge=abs(fract(pitch)-.5);
	float lug=1.-smoothstep(.12,.28,edge);
	float gap=smoothstep(.035,.12,x)*(1.-smoothstep(.02,.085,abs(x-.34)));
	float tread=(lug-.48)*(1.-gap)*fresh*(1.-smoothstep(.17,.5,fwidth(pitch)));
	float depth=.205*floor_mask+.12*flank+.49*tread*floor_mask-.04*lip-.39*relief;
	vec3 shadow=mix(vec3(.205,.172,.146),vec3(.162,.132,.112),wetness);
	shadow=mix(shadow,vec3(.407,.48,.564),snow_cover);
	vec3 highlight=mix(vec3(.892,.789,.619),vec3(.958,.97,.986),snow_cover);
	ALBEDO=depth>0. ? shadow : highlight;
	ALPHA=abs(depth)*strength*(.78+.14*wear)*(.69+.31*fresh)*(1.-smoothstep(.85,1.,x));
}
