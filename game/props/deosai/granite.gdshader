shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
global uniform float wetness;
global uniform float snow_cover;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : filter_linear_mipmap, repeat_enable;
varying vec3 pos;
varying vec3 up;
varying float salt;
varying float height;

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	up = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	salt = fract(dot(MODEL_MATRIX[3].xz,vec2(.131,.371)));
	height = VERTEX.y;
	// Ice-rounded stones: facets only tint the light, they do not cut it.
	NORMAL = normalize(mix(NORMAL,normalize(VERTEX-vec3(0.,.12,0.)),.66));
}
void fragment() {
	vec3 w = pow(abs(up),vec3(3.));
	w /= w.x+w.y+w.z;
	vec2 p = vec2(pos.x+pos.z*.47,pos.y+pos.z*.63);
	vec3 mass = texture(detail_tex,p/3.4).rgb-.5;
	vec3 grit = texture(stone,pos.zy/1.9).rgb*w.x+texture(stone,pos.xz/1.9).rgb*w.y+texture(stone,pos.xy/1.9).rgb*w.z-.5;
	float face = up.y+.37*mass.y+.34*grit.r;
	vec3 body = mix(vec3(.252,.226,.197),vec3(.305,.30,.284),salt);
	float split = 1.-smoothstep(.0,.038,abs(mass.g+.077*grit.r+.08));
	float moss = smoothstep(.14,.24,mass.r+.34*grit.r)*smoothstep(-.1,.57,face);
	body = mix(body,vec3(.30,.235,.085),moss*.45);
	body *= max(.31,(1.+.95*grit.r+.5*mass.r-.34*split));
	body *= .52+.48*smoothstep(.05,.42,height);
	ALBEDO = mix(body*(1.-.39*wetness),vec3(.62,.64,.67),snow_cover*smoothstep(.44,.72,face));
	NORMAL = normalize(NORMAL+vec3(grit.gb*.37,mass.g*.18));
}
