shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying float brightness;
varying float height;
varying float coverage;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),1.);
	height = 1.-UV.y;
	float seed = INSTANCE_CUSTOM.g;
	// Seen from above (drone, trackside bank) an upright card is a thin line on its own shadow.
	// Lean it away from the eye. At driving height it stays upright.
	vec3 d = normalize(root-CAMERA_POSITION_WORLD);
	vec3 up = normalize(mix(vec3(0.,1.,0.),vec3(0.,1.,0.)-d*d.y,.85*smoothstep(.15,.45,-d.y)));
	vec3 p = root + up*height*size.y;
	p += right * VERTEX.x * size.x;
	p.x += size.y * height * (.016+.008*sin(TIME*2.+seed*12.+p.z));
	float tile = INSTANCE_CUSTOM.r;
	UV = .5 * (vec2(mod(tile,2.),floor(tile*.5)) + vec2(seed>.5 ? 1.-UV.x : UV.x,UV.y));
	brightness = .54 + .29*seed;
	coverage = mix(.43,.20,smoothstep(6.,34.,length(p-CAMERA_POSITION_WORLD)));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p,1.);
}
void fragment() {
	vec4 leaf = texture(atlas,UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = coverage;
	NORMAL = VIEW_MATRIX[1].xyz;
	vec3 dry = leaf.rgb * brightness * (.49+.64*height);
	ALBEDO = mix(dry*(1.-wetness*.28),vec3(.78,.80,.82),snow_cover*smoothstep(.41,.98,height)*.57);
}
