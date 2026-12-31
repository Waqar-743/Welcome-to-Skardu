shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
global uniform float snow_cover;
global uniform float wetness;
uniform float clock;
uniform float oldest;
uniform float track_time;
uniform float rubber_time;
uniform float depth_scale;
uniform float rubber;
uniform float skid_start;
uniform float furrow = 1.;
varying float age;
varying float loose;
varying float skid;
varying float strength;
varying float across;

void vertex(){
	age = max(0.,clock-UV2.x);
	float packed_data=floor(UV2.y);
	across=(fract(UV2.y)-.5)/.46;
	skid=smoothstep(skid_start,.78,floor(packed_data/4096.)/63.);
	loose=max(snow_cover,mod(floor(packed_data/64.),64.)/63.);
	float pressure=mod(packed_data,64.)/42.;
	float duration=mix(rubber_time,track_time,loose)*mix(1.,furrow,skid);
	strength=smoothstep(0.,.18,UV2.x-oldest)*(1.-smoothstep(.68*duration,duration,age));
	strength*=min(1.18,sqrt(pressure));
	if(age>=max(track_time,rubber_time)*max(1.,furrow)) VERTEX=vec3(0.);
}

void fragment(){
	// UV.y is distance travelled, not time: the blocks stay in the sand.
	float y=UV.y;
	float wear = sin(3.8*y)+.54*sin(9.1*y+UV.x)+.42*sin(25.7*y);
	float sx=UV.x+.046*wear;
	float x=abs(sx);
	float aa=min(.18,fwidth(sx));
	float fresh=1.-smoothstep(.08*track_time,track_time,age);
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
	float depth=.205*floor_mask+.12*flank+.49*tread*floor_mask*(1.-skid)-.04*lip-.39*relief;
	depth*=depth_scale*(1.+.44*snow_cover+.29*wetness+.17*skid);
	vec3 shadow=mix(vec3(.205,.172,.146),vec3(.106,.078,.054),wetness);
	shadow=mix(shadow,vec3(.42,.477,.53),snow_cover);
	vec3 highlight=mix(vec3(.892,.789,.619),vec3(.958,.97,.986),snow_cover);
	// Hot rubber smears along the path. Mud collects in the grooves,
	// leaving a narrow wet glint on the trailing ridge of the lug.
	float smear=floor_mask*(.86+.09*sin(39.*sx)+.07*wear)+flank*.29;
	float scorch=rubber*skid*smear*(1.-.55*wetness);
	float groove=abs(depth)*(.78+.14*wear)*(.78+.22*fresh);
	vec3 rut=mix(shadow,highlight,step(depth,0.));
	rut+=vec3(.16,.18,.19)*wetness*lip*lug*fresh;
	ALBEDO=mix(vec3(.029,.025,.022),rut,loose);
	ALPHA=clamp(mix(scorch,groove,loose)*strength,0.,.9)*(1.-smoothstep(.85,1.,x));
}
