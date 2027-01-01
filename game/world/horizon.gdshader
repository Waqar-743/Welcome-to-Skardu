shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// Real 240 m relief out to 30 km. Gullies and rock bands finer than the grid are painted and lit here.
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness;
global uniform float snow_cover;
uniform bool alpine = false;
uniform float sea_level = 0.;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = VERTEX; wn = NORMAL; }
float relief(vec2 p) { return texture(detail_tex, p).r * 0.6 + texture(detail_tex, p * 3.1 + 0.4).g * 0.4; }
void fragment() {
	vec3 n = normalize(wn);
	float steep = smoothstep(0.03, 0.22, 1.0 - n.y);
	// Fixed world projections. Rotating a UV by the interpolated normal
	// magnifies tiny changes of slope into bands across an entire ridge.
	vec2 along = normalize(vec2(-n.z, n.x) + 1e-4);
	vec2 p = wp.xz / 2300. + vec2(.00013,-.00021)*wp.y;
	p += .037*(texture(detail_tex,wp.xz/4200.).rg-.5);
	float a = relief(p);
	// Gullies run down the slope. Two fixed upright projections, blended by the way the face looks.
	float wx = smoothstep(.3,.7,n.x*n.x/max(n.x*n.x+n.z*n.z,1e-4));
	float bend = .11*(a-.5);
	float strata = mix(texture(detail_tex,vec2(wp.x/1050.+bend,wp.y/3900.)).r,texture(detail_tex,vec2(wp.z/1050.+bend,wp.y/3900.+.37)).r,wx);
	float rills = mix(texture(detail_tex,vec2(wp.x/390.-bend,wp.y/2100.)).r,texture(detail_tex,vec2(wp.z/390.-bend,wp.y/2100.+.37)).r,wx);
	strata = strata*.58+rills*.42;
	vec2 crags = vec2(wp.x*.73-wp.z*.47,wp.y*.32+wp.z*.13)/935.;
	float grit = texture(detail_tex,crags + .12*vec2(a,strata)).r-.5;
	n = normalize(n + vec3(along.x,.22,along.y)*((strata-.5)*.49+grit*.83)*steep);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = COLOR.rgb * COLOR.rgb;
	float drift = smoothstep(1690.,2380., wp.y + 850.*(a-.5) - 570.*steep);
	if (alpine) drift = smoothstep(4450.,4780.,wp.y+sea_level+320.*(a-.5)+240.*(strata-.5)-230.*steep);
	float snow = max(drift, smoothstep(.50,.78,dot(col,vec3(.333))));
	vec3 stone = mix(vec3(.143,.129,.119),col*.51,.61);
	col = mix(stone,vec3(.565,.576,.59), snow*(1.-steep*smoothstep(.49,.69,a)*.66));
	float powder = smoothstep(.67,.94,n.y + (strata-.5)*.23);
	vec3 face = mix(col,vec3(.69,.7,.72),snow_cover*powder);
	if (alpine) face *= vec3(.71,.78,.87)*(.86+.31*strata);
	ALBEDO = face * (.75+.31*a+.14*(strata-.5)+grit*.24*steep) * (1.-.31*wetness);
}
