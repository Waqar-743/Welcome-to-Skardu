shader_type spatial;
render_mode specular_disabled, cull_disabled, shadows_disabled;
// Glacial flour turquoise. Depth and flow are baked per vertex, so no depth or screen copies are needed.
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.48, 0.59, 0.52);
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
	vec2 capillary = texture(detail_tex,wp.xz/vec2(11.,7.)+TIME*vec2(.044,-.065)).gb-.5;
	vec2 slope = (vec2(r,r0)-.5)*(.089+.09*wetness) + wave*.057 + capillary*.044;
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float depth = info.r + (r-.5)*.14;
	float margin = 1.-smoothstep(.02,.49,depth);
	vec3 c = mix(deep,shallow,margin);
	vec3 ray = reflect(normalize(wp-CAMERA_POSITION_WORLD),n);
	float mirror = (.24+.62*fres)*(1.-.54*margin);
	float foam = (1.-smoothstep(.02,.17,depth))*smoothstep(.44,.71,r+capillary.x*.54);
	ALBEDO = mix(c,vec3(.59,.65,.61),foam) * (1.-mirror) * (.83+.17*snow_cover);
	EMISSION = panorama(ray,.09+.15*wetness)*mirror;
	// Only sun-facing facets catch the disc. A broader lobe catches the sky glare.
	vec3 facet = normalize(n+vec3(capillary.x,0.,capillary.y)*.29);
	vec3 sparkle = reflect(normalize(wp-CAMERA_POSITION_WORLD),facet);
	float sun = max(dot(sparkle,normalize(vec3(-.815,.331,.478))),0.);
	vec2 sheet = wp.xz/vec2(48.,31.)+TIME*vec2(-.024,.05);
	float crests = texture(detail_tex,sheet).g + .47*wave.x;
	float glare = pow(max(dot(ray,normalize(vec3(-.815,.331,.478))),0.),25.);
	float glint = .24*pow(sun,120.) + .86*pow(sun,3100.)
			+ glare*(.047+.75*smoothstep(.61,.81,crests));
	EMISSION += vec3(1.,.89,.71)*glint*(1.-wetness-snow_cover);
}
