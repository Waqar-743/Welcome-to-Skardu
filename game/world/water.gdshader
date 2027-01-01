shader_type spatial;
render_mode specular_disabled, cull_disabled, shadows_disabled, depth_draw_always;
// Glacial flour turquoise. Depth and flow are baked per vertex, so no depth or screen copies are needed.
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D bed : filter_linear, repeat_disable;
uniform vec3 shallow : source_color = vec3(0.48, 0.59, 0.52);
uniform vec3 deep : source_color = vec3(0.13, 0.33, 0.36);
#include "res://world/panorama.gdshaderinc"
global uniform float wetness;
global uniform float snow_cover;
uniform bool alpine = false;
uniform vec3 solar = vec3(-.815,.331,.478);
varying vec3 wp;
varying vec4 info;
// The body opening and the retreating wave have separate lifetimes.
uniform vec4 hull;  // centre.xz, forward.xz
uniform vec4 ford;  // half width, half length, energy, seconds since exit
// Different impact times and centres in each cell, with a sharp leading
// capillary wave and darker trailing trough. Keep each ring inside its cell.
vec3 rain_impact(vec2 p) {
	vec2 id = floor(p);
	vec3 h = fract(id.xyx * vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx+19.19);
	h = fract((h.xxy+h.yzz)*h.zyx);
	float beat = TIME*(1.31+.71*h.x)+h.y;
	vec2 q = fract(p)-.5 + .32*(fract(h.yz+floor(beat)*vec2(.37,.61))-.5);
	float age = fract(beat);
	float d = length(q);
	float ring = d-.307*sqrt(age);
	float amp = smoothstep(0.,.08,age)*(1.-age)*(1.-smoothstep(.015,.063,abs(ring)));
	return vec3(q/max(.01,d)*sin(ring*89.)*amp,amp*(1.-smoothstep(0.,.021,abs(ring))));
}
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
	float near_water = 1.-smoothstep(15.,58.,distance(wp,CAMERA_POSITION_WORLD));
	float bow = 0.;
	float froth = 0.;
	float cabin = 1.;
	float contact = 0.;
	float highlights = 0.;
	if (near_water>0.) {
		vec2 detail = texture(detail_tex,wp.xz/vec2(4.3,2.1)-TIME*vec2(.056,.12)).rg-.5;
		vec3 rain = vec3(0.);
		if (wetness>0.) rain = rain_impact(wp.xz*1.52)*wetness;
		slope += near_water*(rain.xy*.118+detail*.09+capillary*.067+wave*.14);
		highlights = near_water*(rain.z*.28+.145*smoothstep(.29,.43,detail.x+.48*capillary.y));
		if (ford.x>0.) {
			vec2 rel = wp.xz-hull.xy;
			vec2 side = vec2(hull.w,-hull.z);
			float along = dot(rel,hull.zw);
			float width = abs(dot(rel,side));
			contact = (1.-smoothstep(-.14,.65,max(width-ford.x,abs(along)-ford.y)))*(1.-smoothstep(0.,.4,ford.w));
			if (ford.w<=0.) cabin = smoothstep(-.1,0.,max(width-ford.x*.81,abs(along)-ford.y*.82));
			// Older foam spreads downstream. The two arms begin at the bow shoulders.
			float aft = ford.y-along;
			rel -= flow*(ford.w+clamp(aft*.13,0.,1.7))*1.22;
			float u = dot(rel,side);
			float edge = abs(u)-ford.x;
			float nose = along-ford.y-.23+.52*width*width+capillary.x*.12;
			float crest = edge-max(aft,0.)*.31+wave.x*.46+capillary.y*.34;
			float weight = ford.z*near_water*(1.-smoothstep(3.,13.,aft));
			float front = (1.-smoothstep(.07,.55,abs(nose)))*(1.-smoothstep(.76,1.27,width));
			float wake = smoothstep(.0,.62,aft)*(1.-smoothstep(.07,.51+max(0.,aft)*.05,abs(crest)));
			float sides = smoothstep(-.64,.4,aft)*(1.-smoothstep(ford.y*2.,ford.y*2.+1.3,aft))
					*(1.-smoothstep(.12,.68,abs(edge-.16)));
			float broken = smoothstep(.31,.7,r+detail.g*.74+capillary.x*.65);
			bow = weight*max(front,max(sides*.84,wake));
			froth = bow*(.13+.87*broken);
			slope += weight*(front*(hull.zw+side*u)*nose*2.3+side*sign(u)*wake*crest*1.44);
			slope += detail*bow*.47;
		}
	}
	vec3 n = normalize(vec3(slope.x,1.,slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	// CUSTOM0 clamps dry 16 m vertices to zero. Resolve the last metres
	// against the 2 m bed instead, independent of terrain patch LOD.
	vec2 cell = (wp.xz-vec2(2816.,-5120.))*.5;
	float inside = min(min(cell.x,cell.y),1536.-max(cell.x,cell.y));
	float metres = info.r*6.;
	if (inside>0. && info.r<.62) {
		float bottom = texture(bed,(cell+.5)/1537.).r;
		float resolve = smoothstep(0.,8.,inside)*(1.-smoothstep(.38,.62,info.r));
		metres = mix(metres,wp.y-bottom,resolve);
	}
	float wash = metres + wave.x*.17 + (r-.5)*.12 + capillary.y*.055;
	float depth = max(0.,wash/6.);
	float margin = 1.-smoothstep(.02,.49,depth);
	vec3 c = mix(deep,shallow,margin);
	vec3 ray = reflect(normalize(wp-CAMERA_POSITION_WORLD),n);
	float mirror = (.24+.62*fres)*(1.-.54*margin);
	float foam = (1.-smoothstep(.023,.115,abs(wash-.20)))*smoothstep(.45,.70,r+capillary.x*.38);
	// Keep the moving foam clear of the hard triangle intersection, even
	// at the crest of a ripple.
	float opacity = min(1.,smoothstep(.025,.66,wash)+.44*foam)*smoothstep(.04,.19,metres);
	if (alpine) {
		// The real bed, darkened and cobbled in the terrain pass, shows through here.
		// A rippling pair of broken seams outlines the shallow racing line.
		float riffle = smoothstep(.36,.77,r+wave.x*.45+capillary.x*.46);
		float lip = 1.-smoothstep(.012,.068,abs(wash-.155));
		float seam = 1.-smoothstep(.006,.042,abs(wash-.274+wave.x*.09));
		foam = max(.24*foam, (.51*lip+.35*seam)*riffle*near_water);
		mirror = (.101+.05*margin+.40*fres)*(1.-.37*margin);
		// Long broken ridges slide downstream where the water is only knee deep.
		vec2 run = length(flow)>.02 ? normalize(flow) : vec2(.8,.6);
		vec2 stream = vec2(dot(wp.xz,vec2(-run.y,run.x))/3.1,dot(wp.xz,run)/12.7-TIME*.085);
		float ridge = texture(detail_tex,stream).g+.45*capillary.x+.3*wave.y;
		float knee = near_water*margin*smoothstep(.09,.24,metres);
		float crest_line = smoothstep(.56,.70,ridge)*(1.-smoothstep(.70,.86,ridge));
		foam += knee*crest_line*(.10+.42*smoothstep(.42,.66,r0+.8*capillary.y));
		opacity = min(1.,.107+.175*fres+.93*smoothstep(.23,1.39,wash)+.73*foam)*smoothstep(.0,.075,metres);
		// Leave the submerged road visible right up to the tyres.
		contact = 0.;
		highlights += .24*foam+near_water*.067*riffle*margin;
	}
	ALPHA = mix(1.,max(opacity,contact*smoothstep(.1,.48,metres)),smoothstep(0.,8.,inside))*cabin;
	// Write depth with the existing blended pass. Otherwise the ground
	// contact shadow and lamp glass can draw through metres of water.
	if (ALPHA<.004) { discard; }
	c *= 1.-.32*contact;
	mirror *= 1.-froth*.84;
	ALBEDO = mix(c,vec3(.59,.65,.61),max(foam,froth)) * (1.-mirror) * (.83+.17*snow_cover);
	EMISSION = panorama(ray,.09+.15*wetness-.052*near_water)*mirror;
	EMISSION += vec3(.92,.99,1.)*(froth*.63+highlights*(.23+fres));
	// Only sun-facing facets catch the disc. A broader lobe catches the sky glare.
	vec3 facet = normalize(n+vec3(capillary.x,0.,capillary.y)*.29);
	vec3 sparkle = reflect(normalize(wp-CAMERA_POSITION_WORLD),facet);
	float sun = max(dot(sparkle,normalize(solar)),0.);
	vec2 sheet = wp.xz/vec2(48.,31.)+TIME*vec2(-.024,.05);
	float crests = texture(detail_tex,sheet).g + .47*wave.x;
	float glare = pow(max(dot(ray,normalize(solar)),0.),25.);
	float glint = .24*pow(sun,120.) + .86*pow(sun,3100.)
			+ glare*(.047+.75*smoothstep(.61,.81,crests));
	EMISSION += vec3(1.,.89,.71)*glint*(1.-wetness-snow_cover);
}
