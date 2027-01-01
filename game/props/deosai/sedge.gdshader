shader_type spatial;
render_mode cull_disabled, unshaded;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float reach;
varying float shade;
varying float blue;
varying float tip;
varying float dissolve;

void vertex() {
	vec3 anchor = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD-anchor;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z)+vec3(.00001,0.,0.));
	float d = max(.01,length(eye));
	float seed = INSTANCE_CUSTOM.g;
	float tile = floor(INSTANCE_CUSTOM.r+.01);
	float shadow = (INSTANCE_CUSTOM.r-tile)*1.25*(1.-wetness-snow_cover);
	float h = length(MODEL_MATRIX[1].xyz);
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 up = mix(vec3(0.,1.,0.),INV_VIEW_MATRIX[1].xyz,smoothstep(.64,.99,eye.y/d)*.72);
	tip = 1.-UV.y;
	vec3 offset = right*VERTEX.x*w;
	vec3 stem = anchor+offset+up*h*tip;
	stem.y += dot(offset.xz,INSTANCE_CUSTOM.ba*2.-1.)*(1.-tip);
	float gust = sin(dot(anchor.xz,vec2(.54,.23))+TIME*3.+seed*.73);
	stem.x += h*tip*(.069+.07*gust)*(.80+wetness);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(stem,1.);
	UV = .5*(vec2(mod(tile,2.),floor(tile*.5))+vec2(seed>.5 ? 1.-UV.x : UV.x,UV.y));
	shade = (.74+.21*seed)*(1.-.58*shadow);
	blue = step(2.5,tile)*smoothstep(.16,.45,seed);
	dissolve = smoothstep(.14*reach,.66*reach,d);
}

void fragment() {
	vec4 leaf = texture(atlas,UV);
	float jitter = fract(52.9829*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALPHA = leaf.a*(1.-dissolve);
	ALPHA_SCISSOR_THRESHOLD = .19+.53*jitter;
	// Cool violet florets only. Leave the green stems and red primulas intact.
	float petals = blue*smoothstep(.0,.15,leaf.b-leaf.r*.74)*smoothstep(.23,.62,tip);
	vec3 pigment = leaf.rgb*shade*vec3(.917,.971,.837)*(.58+.48*smoothstep(.0,.64,tip));
	pigment *= mix(vec3(1.),vec3(.63,1.12,1.27),petals);
	ALBEDO = mix(pigment*(1.-wetness*.28),vec3(.741,.77,.81),snow_cover*(.34+.44*tip));
}
