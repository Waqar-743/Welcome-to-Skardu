shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, skip_vertex_transform;
global uniform float wetness;
global uniform float snow_cover;
uniform float clock;
uniform sampler2D smoke : filter_linear_mipmap, repeat_disable;
uniform sampler2D ground : filter_linear, repeat_disable;
uniform vec3 sun_dir;
uniform vec3 car_pos;

uniform vec2 wind;
uniform bool rival;
uniform float density;
uniform vec4 area_cap;
uniform float lift;
uniform float span;
uniform vec4 life; // jet, rolling cloud, silt, impact
uniform vec4 road; // dust, slip threshold, smoke, smoke lifetime
uniform vec3 snow; // lifetime multiplier, density, glint
uniform vec3 clods;
uniform float mist;
uniform float mud_zoom;
uniform float smoke_stretch;
uniform float tumble = 1.;
uniform float billow = 1.;
varying vec3 light_dir;
varying vec4 tint;
varying vec3 shape; // erosion, direct light strength, sparkle
varying vec2 atlas;
varying float height;
varying float clearance;

void vertex() {
	float age = max(0.,clock-INSTANCE_CUSTOM.x);
	float layer = floor(INSTANCE_CUSTOM.y);
	float rand = fract(INSTANCE_CUSTOM.y);
	float seed = fract(17.37*rand);
	float other = fract(53.13*rand);
	vec2 throw_dir = INSTANCE_CUSTOM.zw;
	float energy = COLOR.r*1.65;
	float sand = COLOR.g;
	float slide = COLOR.a;
	float curl = mix(1.,tumble,slide);
	float skid = smoothstep(road.y,1.,slide);
	float loose = max(sand,snow_cover);
	float rubber = (1.-loose)*skid*(1.-wetness);
	bool landing = layer>3.5;
	bool grit = (layer>2.5 && layer<3.5) || (landing && wetness>.5);
	float powder = snow_cover;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float duration;
	float rise;
	float alpha;
	vec2 size;
	vec2 drift;
	float angle = (seed-.5)*5.9+(other-.5)*age*2.8;
	float tile = floor(COLOR.b*7.+.5);
	vec2 uv = UV;
	float abrasion = .02;
	float shade = .0;
	float sparkle = 0.;
	vec3 base = mix(vec3(.659,.594,.504),vec3(.69,.553,.392),sand);
	base = mix(base,vec3(.851,.884,.923),powder);
	base = mix(base,vec3(.69,.655,.61),rubber);
	if (layer<.5) {
		// Compressed, fast sheet rolling out from the tread. Project the
		// launch direction onto the camera so it foreshortens head-on.
		duration = life.x*(.91+.18*seed);
		float t = age/duration;
		drift = throw_dir*age*(1.-.44*t);
		rise = .038+(.92+rand*1.12+slide*1.54*curl)*lift*age-2.8*age*age;
		vec3 jet = vec3(throw_dir.x,.86,throw_dir.y)+(rival ? vec3(0.) : 2.7*(origin-car_pos));
		vec2 axis = (mat3(VIEW_MATRIX)*jet).xy;
		angle = atan(axis.y,axis.x)+(other-.5)*.19;
		float broadside = min(1.,length(axis)/max(.01,length(jet)));
		size = vec2(.80+.42*broadside+age*(6.1+8.4*broadside),.47+age*5.1);
		size *= vec2(.84+.35*slide,.63+.59*slide);
		alpha = 1.17*smoothstep(0.,.021,age)*(1.-smoothstep(.32,1.,t));
		shade = .58-.37*t;
		abrasion += t*.18;
		if (wetness>.5) {
			base=mix(vec3(.48,.445,.40),vec3(.37,.285,.216),sand);
			// Let the spray clear the ground fade before it spreads out.
			rise*=mix(.4,.86,sand);
			size*=vec2(1.12,.48);
			alpha*=mix(.19,mist,sand);
		} else if (rubber>0.) {
			size*=vec2(1.+.12*rubber,1.-.27*rubber);
		}
	} else if (layer<1.5 || (landing && !grit)) {
		duration = landing ? life.w : mix(life.y*(.86+.28*rand)*mix(1.,snow.x,powder),road.w,rubber);
		float t = age/duration;
		float roll = 1.-exp(-age*3.2*curl);
		angle += (other-.5)*roll*slide*curl;
		drift = throw_dir*roll*.32 + wind*(age-roll*.29);
		rise = (.24+rand*.76)*roll+age*(.46+seed*.47);
		float width = (.40+roll*2.34+age*2.6)*(.77+.54*other)*(.79+.23*energy);
		size = vec2(1.22,.83+.24*seed)*width*(.64+.52*slide);
		rise*=lift*(.66+.95*slide*curl);
		alpha = smoothstep(.0,.084,age)*(.76-.27*t)*(1.-smoothstep(.35,1.,t));
		shade = .48*(1.-roll)+.17*(1.-seed);
		abrasion += .34*t;
		if (rubber>0. && !landing) {
			// The plume shears along the wake. Reduce area as it stretches.
			vec3 wake=vec3(throw_dir.x,.65,throw_dir.y)+(rival ? vec3(0.) : origin-car_pos);
			vec2 axis=(mat3(VIEW_MATRIX)*wake).xy;
			angle=atan(axis.y,axis.x)+(other-.5)*.18;
			float stretch=mix(1.,smoke_stretch,rubber);
			size*=vec2(stretch,(1.-.24*rubber)/stretch);
			rise*=1.-.24*rubber;
		}
		if (landing) {
			drift = throw_dir*roll*.45+wind*age*.38;
			rise*=.62;
			size=vec2(.88,.54)*width;
			alpha*=1.3;
		}
	} else if (layer<2.5) {
		duration = life.z*(.96+.08*seed)*mix(1.,snow.x,powder);
		float t = age/duration;
		drift = wind*age*(.80+.24*other)+throw_dir*.4;
		rise = .56+age*(.25+rand*.41)+.32*sin(age*2.+rand*8.);
		size = vec2(4.1+age*2.2,2.8+age*1.26)*(.57+.52*slide);
		alpha = .27*smoothstep(.34,1.15,age)*(1.-smoothstep(.31,1.,t));
		if (!rival) alpha *= smoothstep(2.,5.,length(origin.xz+drift-car_pos.xz));
		abrasion += t*.215;
	} else {
		// Each clod and its accompanying grit share a ballistic trajectory.
		float launch = max(.05,lift*(1.08+1.67*seed+.68*energy+.74*slide));
		duration = 2.*launch/9.81;
		rise = age*(launch-4.905*age);
		drift = throw_dir*age;
		size = vec2(mix(mix(clods.x,clods.y,wetness),clods.z,powder)*(.58+.57*other));
		tile = 8.;
		// Enlarge the lump in the atlas, leaving the projected card budget alone.
		vec2 cluster = floor(vec2(rand,seed)*2.);
		if (wetness>.5) {
			// The upper right cluster has chips crossing both cropped edges.
			cluster.y=max(cluster.x,cluster.y);
			uv=(UV-.5)/mud_zoom+.5;
		}
		uv = (uv+cluster)*.5;
		angle += age*(rand-.5)*15.;
		alpha = 1.47*(1.-smoothstep(.78,1.,age/duration));
		shade = .47+.28*rand;
		base = mix(base,vec3(.2,.148,.104),wetness);
		sparkle = powder*snow.z*pow(.5+.5*sin(age*38.+26.*other),5.);
	}
	if (!grit) {
		size *= span;
		float dust = mix(road.x,1.,loose);
		if (wetness<.5) alpha *= dust+rubber*road.z;
		if (powder>.5) {
			alpha*=snow.y;
			sparkle=snow.z*.26*pow(.5+.5*sin(age*17.+26.*other),6.);
		}
	}
	sparkle*=smoothstep(.01,.32,sun_dir.y);
	vec3 world = origin+vec3(drift.x,rise,drift.y);
	vec3 center = (VIEW_MATRIX*vec4(world,1.)).xyz;
	float z = -center.z;
	float near_fade = smoothstep(1.75,3.65,z);
	if (grit) near_fade = smoothstep(.68,1.8,z);
	// Keep the chase sightline clear even while turning back through a cloud.
	float projection = abs(PROJECTION_MATRIX[1][1]);
	if (projection<1.85 || rival) {
		float limit = layer<.5 ? area_cap.x : (grit ? area_cap.z : area_cap.y);
		limit *= rival ? area_cap.w : mix(.79,grit ? 1. : billow,slide);
		if (!grit) {
			float corridor = 1.-smoothstep(.035,.22,abs(center.x)/max(.1,z));
			float ahead = rival ? 1. : smoothstep(-1.,2.,z-distance(CAMERA_POSITION_WORLD,car_pos));
			float high = smoothstep(-.18,.015,(center.y+.4*size.y)/max(.1,z));
			near_fade *= 1.-mix(.87,.5,rival ? 0. : slide)*corridor*max(ahead,high);
		}
		float area = abs(PROJECTION_MATRIX[0][0])*projection*size.x*size.y;
		float scale = min(1.,sqrt(4.*limit/max(.0001,area))*max(z,0.));
		size *= scale;
		near_fade *= smoothstep(.19,.61,scale);
	}
	alpha *= near_fade * energy * density * (grit || landing ? 1. : curl);
	if (age>=duration || alpha<.003) size=vec2(0.);
	vec2 turn=vec2(cos(angle),sin(angle));
	mat2 rotate=mat2(turn,vec2(-turn.y,turn.x));
	float mirror = rand<.5 ? -1. : 1.;
	vec2 offset = rotate*(VERTEX.xy*vec2(mirror,1.));
	if (layer<.5 || rubber>0.) offset = rotate*(VERTEX.xy*vec2(mirror,1.)*size);
	else offset*=size;
	height = offset.y/max(.001,size.y);
	vec3 light = mat3(VIEW_MATRIX)*sun_dir;
	light_dir = vec3((light.xy*rotate)*vec2(mirror,-1.),light.z);
	atlas = (vec2(mod(tile,3.),floor(tile/3.))+uv)/3.;
	shape = vec3(abrasion,1.-.78*wetness-.63*powder,sparkle);
	tint = vec4(base*mix(vec3(1.),vec3(.72,.70,.69),shade),min(1.,alpha));
	VERTEX = center+vec3(offset,0.);
	// Approximate the ground intersection at four corners, leaving the
	// fragment stage with a single density and normal texture read.
	vec3 corner = world + mat3(INV_VIEW_MATRIX)*vec3(offset,0.);
	float level = textureLod(ground,((corner.xz-vec2(2816.,-5120.))*.5+.5)/1537.,0.).r;
	clearance = (corner.y-level)/(.062+size.y*.095);
	POSITION = PROJECTION_MATRIX*vec4(center+vec3(offset,0.),1.);
}

void fragment() {
	vec3 field = texture(smoke,atlas).rgb;
	vec2 n = field.rg*2.-1.;
	float mass = field.b;
	float falloff = smoothstep(shape.x,.92,mass);
	falloff *= .35+.65*falloff; // thin the torn edge, keep the core
	vec3 normal = vec3(n,sqrt(max(.0,1.-dot(n,n))));
	float lit = dot(normal,light_dir);
	float back = max(0.,-light_dir.z);
	float rim = smoothstep(.35,.96,lit+.64*back) * (1.-smoothstep(.35,.94,mass));
	float value = (.18*lit+.088*back)*shape.y;
	vec3 light = mix(vec3(.70,.756,.855),vec3(1.),clamp(.73+.96*value+(height-.1)*.48,0.,1.));
	ALBEDO = tint.rgb*light*(1.+value)+vec3(1.,.80,.60)*(.075*rim*shape.y)+vec3(shape.z*smoothstep(.38,.91,lit+.24*back));
	ALPHA = tint.a*falloff*smoothstep(-.08,1.,clearance);
}
