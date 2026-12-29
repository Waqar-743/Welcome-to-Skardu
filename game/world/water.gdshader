shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled, shadows_disabled;
// Glacial flour turquoise. Depth and flow are baked per vertex, so no depth or screen copies are needed.
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.40, 0.50, 0.46);
uniform vec3 deep : source_color = vec3(0.13, 0.33, 0.36);
#include "res://world/panorama.gdshaderinc"
global uniform float wetness;
global uniform float snow_cover;
varying vec3 wp;
varying vec4 info;
void vertex() { wp = VERTEX; info = CUSTOM0; }
void fragment() {
	vec2 flow = (info.gb * 2.0 - 1.0) * info.a;
	float t0 = fract(TIME * 0.12), t1 = fract(TIME * 0.12 + 0.5);
	float r0 = texture(detail_tex, wp.xz / 22.0 - flow * t0 * 0.5).g;
	float r1 = texture(detail_tex, wp.xz / 22.0 - flow * t1 * 0.5 + 0.37).g;
	float r = mix(r0, r1, abs(t0 * 2.0 - 1.0)) + 0.35 * (texture(detail_tex, wp.xz / 70.0 + TIME * 0.004).r - 0.5);
	vec2 wave = texture(detail_tex,wp.xz/vec2(164.,68.)+TIME*vec2(.003,-.007)).rg-.5;
	vec2 slope = (vec2(r,r0)-.5)*(.073+.09*wetness) + wave*.046;
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 c = mix(shallow, deep, smoothstep(0.0, 0.55, info.r));
	c += smoothstep(0.62, 0.85, r) * 0.05 * info.a;
	vec3 ray = reflect(normalize(wp-CAMERA_POSITION_WORLD),n);
	float mirror = .22+.64*fres;
	ALBEDO = c * (1.-mirror) * (.8+.2*snow_cover);
	EMISSION = panorama(ray,.055+.15*wetness)*mirror;
	float glint = pow(max(dot(ray,normalize(vec3(-.815,.331,.478))),0.),1200.);
	EMISSION += vec3(1.,.85,.65)*glint*(1.-wetness-snow_cover);
	ROUGHNESS = 0.18;
	SPECULAR = 0.5;
}
