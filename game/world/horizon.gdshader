shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
// Real 240 m relief out to 30 km. Gullies and rock bands finer than the grid are painted and lit here.
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
global uniform float wetness;
global uniform float snow_cover;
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
	float b = relief(p + vec2(0.012, 0.0));
	float c = relief(p + vec2(0.0, 0.012));
	n = normalize(n + (vec3(along.x, 0.0, along.y) * (a - b) * 3.4 + vec3(0.0, a - c, 0.0) * 2.0) * steep);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = COLOR.rgb * COLOR.rgb;
	float drift = smoothstep(1690.,2380., wp.y + 850.*(a-.5) - 570.*steep);
	float snow = max(drift, smoothstep(.50,.78,dot(col,vec3(.333))));
	vec3 stone = mix(vec3(.143,.129,.119),col*.51,.61);
	col = mix(stone,vec3(.49,.53,.57), snow*(1.-steep*smoothstep(.49,.69,a)*.66));
	ALBEDO = mix(col,vec3(.43,.48,.53),snow_cover*smoothstep(.46,.93,n.y)) * (.68 + a * .42) * (1.-.15*wetness);
}
