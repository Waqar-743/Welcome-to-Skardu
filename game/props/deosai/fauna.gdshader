shader_type spatial;
render_mode cull_disabled, unshaded;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying float shade;
varying float burrow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 face = MAIN_CAM_INV_VIEW_MATRIX[3].xyz-root;
	vec3 right = normalize(vec3(face.z,0.,-face.x)+vec3(.0001,0.,0.));
	float tile = INSTANCE_CUSTOM.r;
	burrow = max(0.,tile-3.);
	if (burrow<.5) {
		float height = 1.-UV.y;
		float dive = INSTANCE_CUSTOM.g;
		float dir = INSTANCE_CUSTOM.b;
		float breath = sin(TIME*3.+root.x);
		vec3 p = root+right*(VERTEX.x*length(MODEL_MATRIX[0].xyz));
		p.y += length(MODEL_MATRIX[1].xyz)*(height*(1.+.014*breath)-.045);
		p.y -= dive*(.41+dir*VERTEX.x*.22);
		p += right*dir*dive*.21;
		POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
		UV = .5*(vec2(mod(tile,2.),floor(tile*.5))+vec2(dir>0. ? UV.x : 1.-UV.x,UV.y));
		shade = (.622+.294*smoothstep(.03,.5,height))*INSTANCE_CUSTOM.a;
	} else {
		POSITION = PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
		shade = 1.;
	}
}
void fragment() {
	vec4 fur = texture(atlas,UV);
	float rim = length(UV-.5);
	vec3 soil = mix(vec3(.041,.028,.017),vec3(.147,.108,.079),smoothstep(.19,.31,rim));
	ALPHA = mix(fur.a,1.-smoothstep(.42,.48,rim+.09*fur.g),min(1.,burrow));
	ALPHA_SCISSOR_THRESHOLD = .46;
	if (burrow>1.5) {
		ALPHA = .88*(1.-smoothstep(.09,.49,rim));
		ALPHA_SCISSOR_THRESHOLD = fract(52.9829*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	}
	ALBEDO = mix(fur.rgb*shade,soil,min(1.,burrow))*(1.-.18*wetness-.08*snow_cover);
}
