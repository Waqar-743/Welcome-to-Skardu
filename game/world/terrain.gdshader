shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D drift : filter_linear_mipmap_anisotropic, repeat_enable;
// Heights live on the GPU: every LOD patch is the same small grid, displaced here.
#include "res://world/scan.gdshaderinc"
uniform sampler2D height_tex : filter_nearest, repeat_disable;
uniform sampler2D color_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D data_tex : filter_linear, repeat_disable;   // normal.xz, sky visibility, town
uniform sampler2D splat_tex : filter_linear, repeat_disable;  // veg, sand, rock, water
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D fine_tex : filter_nearest, repeat_disable;               // race area, 2 m heights
uniform sampler2D rally_surface : filter_linear, repeat_disable;           // normal.xz, openness, sand
uniform sampler2D rally_mask : filter_linear, repeat_disable;              // signed metres from the centre of the piste
const vec2 RALLY = vec2(2816.0, -5120.0);
global uniform float wetness;
global uniform float snow_cover;
uniform float fine = 1.0; // 0 on Low
varying vec2 wuv;
varying vec3 wpos;
varying float vdist;
bool in_rally(vec2 w) { vec2 q = w - RALLY; return min(q.x, q.y) >= 0.0 && max(q.x, q.y) <= 3072.0; }

void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xz;
	ivec2 t = clamp(ivec2(round((w + 8192.0) / 8.0)), ivec2(0), ivec2(2048));
	float g = in_rally(w) ? texelFetch(fine_tex, ivec2(round((w - RALLY) / 2.0)), 0).r : texelFetch(height_tex, t, 0).r;
	float y = g - VERTEX.y * length(MODEL_MATRIX[0].xyz) * 5.0; // VERTEX.y = 1 on skirts
	VERTEX.y = y;
	wuv = (w + 8192.0) / 16384.0;
	wpos = vec3(w.x, y, w.y);
	vdist = distance(CAMERA_POSITION_WORLD, wpos);
	vec2 n = texture(data_tex, wuv).rg * 2.0 - 1.0;
	NORMAL = normalize(vec3(n.x, sqrt(max(0.02, 1.0 - dot(n, n))), n.y));
}

float hash1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.5); }

// Terraced plots. The satellite says where crops grow and how green they are; the outlines are too small for its 10 m
// pixels, so plot shapes are invented in the size and layout seen in ground photographs.
vec4 plots(vec2 p, float green, float dist) {
	vec2 region = floor((p + 34.0 * sin(p.yx / 71.0 + vec2(0.0, 1.7))) / 330.0);
	float a = (hash1(region) - .5) * 1.5 + .3;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p;
	q += 3.2 * sin(q.yx / vec2(37.0, 29.0) + region) + .5 * sin(q.yx / 6.1);
	float row = floor(q.y / 21.0);
	q.x += hash1(vec2(row, region.x)) * 60.0;
	float len = 34.0 + 22.0 * hash1(vec2(row, 7.0));
	vec2 id = vec2(floor(q.x / len), row);
	float h = hash1(id + region * 17.0);
	vec2 e = vec2(len * (.5 - abs(fract(q.x / len) - .5)), 21.0 * (.5 - abs(fract(q.y / 21.0) - .5)));
	float w = max(fwidth(q.y), .02);
	float edge = 1.0 - smoothstep(.55, .75 + w, min(e.x, e.y));
	float pick = h * .62 + (1.0 - green) * .5;
	vec3 c = pick < .34 ? vec3(.105, .185, .040) : pick < .52 ? vec3(.165, .225, .055) : pick < .66 ? vec3(.245, .225, .075) : pick < .86 ? vec3(.36, .275, .115) : vec3(.205, .145, .092);
	c *= .84 + .32 * hash1(id + 3.7);
	vec2 field = texture(detail_tex,p/16.).rg;
	float rows = .5 + .5*sin(q.y*7.6 + 4.*field.r + .85*sin(q.x*.51));
	c = mix(c,vec3(.235,.207,.147),.44);
	c *= .86 + .28*field.r - .076*rows*field.g*(1.-smoothstep(25.,80.,dist));
	c = mix(c, vec3(.135, .150, .060), edge * .8);        // grassy bund between plots
	return vec4(c, edge);
}

void fragment() {
	vec3 base = texture(color_tex, wuv).rgb;
	vec4 data = texture(data_tex, wuv);
	vec2 n2 = data.rg * 2.0 - 1.0;
	vec3 n = normalize(vec3(n2.x, sqrt(max(0.02, 1.0 - dot(n2, n2))), n2.y));
	vec4 s = texture(splat_tex, wuv);
	float lateral = 60.0;
	vec2 rq = wpos.xz - RALLY;
	float rally = smoothstep(4.0, 40.0, min(min(rq.x, rq.y), 3072.0 - max(rq.x, rq.y)));
	if (rally > 0.0) {
		vec2 ruv = (rq / 2.0 + 0.5) / 1537.0;
		vec4 rs = texture(rally_surface, ruv);
		n2 = mix(n2, rs.rg * 2.0 - 1.0, rally);
		n = normalize(vec3(n2.x, sqrt(max(0.02, 1.0 - dot(n2, n2))), n2.y));
		data.b *= mix(1.0, rs.b, rally);
		s.g = mix(s.g, rs.a, rally);
		lateral = texture(rally_mask, ruv).r;
	}
	vec4 d1 = texture(detail_tex, wpos.xz / 173.0);
	float crag = 1.0 - smoothstep(110.0, 280.0, distance(wpos.xz, vec2(-2575.0, -1010.0)));   // the fort stands on bare rock
	// Use the continuous slope field across LOD transitions. Face normals
	// from the coarse terrain triangles used to draw steps across scree.
	float steep = smoothstep(.024-crag*.01,.175-crag*.08,
			1.-n.y + (d1.g-.5)*.10 + (texture(detail_tex,wpos.xz/41.).r-.5)*.068);
	// satellite colour: keep hue, pull towards the grey stone and pale silt seen in ground photographs
	float lum = dot(base, vec3(0.33, 0.5, 0.17));
	base *= 0.215 * pow(lum / 0.40, 0.85) / max(lum, 0.01);           // display brightness -> plausible albedo
	lum = dot(base, vec3(0.33, 0.5, 0.17));
	base = clamp(base, vec3(lum) * vec3(0.7, 0.8, 0.45), vec3(lum) * vec3(1.28, 1.12, 1.1));   // October fields come out blood red otherwise
	base = mix(vec3(lum) * vec3(1.03, 1.0, 0.94), base, 0.66 + s.r * 0.25);
	base = mix(base, (vec3(lum) * 0.42 + 0.062) * vec3(1.04, 0.99, 0.93), steep * 0.85);
	base = mix(base, vec3(lum) * vec3(1.18, 1.0, .765) * .76, s.g * .8);                       // warm river and dune sand
	base *= 0.80 + d1.r * 0.40;
	float crop = smoothstep(.34, .52, s.r + (d1.b - .5) * .22) * (1.0 - steep) * (1.0 - smoothstep(.03, .3, s.a));
	if (crop > .01) {
		vec4 plot = plots(wpos.xz, clamp((base.g / max(base.r, .01) - .82) * 2.1, 0.0, 1.0), vdist);
		base = mix(base, plot.rgb, crop * .86);
	}
	vec3 mul = vec3(1.0);
	vec3 nd = vec3(0.0);
	float occ = 1.0;
	// cliffs: two upright projections at two scales; the large one gives crags that carry for kilometres
	if (steep > 0.02) {
		float wx = n.x * n.x / max(n.x * n.x + n.z * n.z, 1e-4);
		wx = smoothstep(0.25, 0.75, wx);
		vec2 warp = (d1.rg-.5)*vec2(8.,3.);
		vec2 ua = vec2(wpos.z, -wpos.y)+warp, ub = vec2(wpos.x, -wpos.y)-warp;
		vec3 b1 = mix(bump(ub / 95.0, 3), bump(ua / 95.0 + 0.4, 3), wx);
		vec3 c1 = mix(ratio(ub / 95.0, 3), ratio(ua / 95.0 + 0.4, 3), wx);
		float far = 1.0 - smoothstep(4800.0, 9800.0, vdist);
		vec3 acc = b1 * 1.32 * far;
		vec3 cm = mix(vec3(1.0), c1, 0.87 * far);
		float cl = 1.0 - smoothstep(120.0, 420.0, vdist);
		if (cl > 0.01 && fine > 0.5) {
			vec3 b2 = mix(bump(ub / 11.0, 3), bump(ua / 11.0, 3), wx);
			cm *= mix(vec3(1.0), mix(ratio(ub / 11.0, 3), ratio(ua / 11.0, 3), wx), cl * 0.9);
			acc += b2 * cl * .55;
			occ = mix(1.0, b2.z, cl * steep);
		}
		vec3 side = mix(vec3(1.0, 0.0, 0.0), vec3(0.0, 0.0, 1.0), wx);
		nd += (side * acc.x + vec3(0.0, 1.0, 0.0) * acc.y) * steep;
		mul = mix(mul, cm, steep);
	}
	// valley floor
	float flatw = 1.0 - steep;
	float cl2 = 1.0 - smoothstep(70.0, 260.0, vdist);
	if (flatw > 0.02 && cl2 > 0.01 && rally < .01) {
		vec2 uv = wpos.xz;
		int la = 5; float sa = 3.2;                              // dusty earth with pebbles
		if (d1.g + (texture(detail_tex, uv / 29.0).r - 0.5) * 0.3 > 0.60) { la = 0; sa = 2.3; }   // patches of river stones
		if (s.r > 0.42 && s.r > s.g) { la = 1; sa = 3.7; }          // dry autumn grass
		else if (s.g + (d1.b - 0.5) * 0.3 > 0.45) { la = 2; sa = 4.6; }                 // silt and dune sand
		else if (data.a > 0.45) { la = 5; sa = 3.4; }               // trodden earth in town
		else if (s.b > 0.45) { la = 4; sa = 4.2; }                 // scree
		// two turned copies, swapped by a slow noise, so the scan never shows its repeat
		vec2 turned = mat2(vec2(.79, .613), vec2(-.613, .79)) * uv / (sa * 1.37) + .37;
		float swap = smoothstep(.40, .60, texture(detail_tex, uv / 19.0).g);
		vec3 g = mix(ratio(uv / sa, la), ratio(turned, la), swap) * mix(vec3(1.0), ratio(turned / 4.7, la), 0.35);
		mul = mix(mul, mix(vec3(1.0), g, la == 0 ? 0.6 : 0.85), flatw * cl2);
		if (fine > 0.5) {
			vec3 b = bump(uv / sa, la);
			nd += vec3(b.x, 0.0, -b.y) * mix(.57,.24,data.a) * flatw * cl2;
			occ = mix(occ, b.z, flatw * cl2 * 0.8);
		}
	}
	vec3 c = base * clamp(mul, 0.25, 2.0);
	// Loose, warmer talus accumulates below the exposed rock. Preserve
	// the broad satellite colour and break up snow on wind-scoured faces.
	float talus = s.b * (1.-steep) * smoothstep(.016,.14,1.-n.y);
	c = mix(c,vec3(.28,.25,.218)*(.80+.37*d1.r),.41*talus);
	float snow = smoothstep(1680.,2380.,wpos.y + 710.*(d1.r-.5) - steep*420.);
	c = mix(c,vec3(.49,.53,.57)*(.84+.23*d1.g),snow);
	c = mix(c, c * vec3(0.92, 1.02, 0.70), s.r * 0.5 * flatw * (1.0 - crop));
	c *= mix(vec3(1.0), vec3(1.0, 0.90, 0.76), data.a * flatw * (1.0 - s.r));   // trodden town ground is browner than from orbit
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.35, 1.0 - s.a));        // wet shoreline
	// Cross-cut gullies and shade the scree between exposed strata.
	float mountain = smoothstep(60.,310.,wpos.y) * (1.-snow);
	vec2 rock_uv = vec2(wpos.x+wpos.z*.74, wpos.y*.47+wpos.z*.18)/590.;
	vec3 strata = texture(detail_tex, rock_uv + d1.rg*.046).rgb;
	c *= 1. + mountain * (-.29 + (strata.r-.5)*.86 + (d1.g-.5)*.52);
	float bank = wetness*smoothstep(320.,990.,wpos.y+680.*(strata.r-.5)+440.*(d1.r-.5));
	c = mix(c,vec3(.35,.39,.43),bank*.82);
	float shade = texture(detail_tex,wpos.xz/5700.+TIME*vec2(.00036,.00011)).r;
	c *= .79+.24*smoothstep(.31,.69,shade);
	float wheel = 0.;
	float piste = 0.;
	float pool = 0.;
	if (rally > .01) {
		vec2 uv = wpos.xz;
		vec3 dust = texture(detail_tex,uv/26.).rgb;
		float edge = abs(lateral) + (dust.g-.5)*1.18 + (d1.g-.5)*1.7;
		piste = 1.-smoothstep(3.45,6.1,edge);
		float grit = smoothstep(.35,.79,dust.r*.74+.33*d1.g-.12*s.g)*(1.-.69*s.g);
		vec3 sand = vec3(.319,.295,.261) * (.68+.48*d1.r+.16*dust.g);
		sand *= mix(1.,.76,grit);
		float fade = rally*(1.-smoothstep(380.,1310.,vdist))*(1.-smoothstep(.1,.69,s.a));
		c = mix(c,sand,fade*.87);
		c *= 1.-.25*smoothstep(.08,.37,n.x-.55*n.z)*rally;
		if (cl2 > .001) {
			vec2 coord = uv/3.74 + (d1.xy-.5)*.035;
			vec3 grains = texture(drift,coord).rgb;
			vec2 rocky = uv/2.75;
			vec3 pebble = ratio(rocky,0);
			vec3 stone = bump(rocky,0);
			float ripple = (grains.b-.5)*(1.-piste)*(1.-grit)*(1.-smoothstep(7.,31.,vdist));
			nd.xz += cl2*(ripple*vec2(.23,.064)+stone.xy*grit*.38);
			c *= 1.+cl2*((pebble-1.)*grit*.51+(grains.r-.5)*.54+ripple*.22
				- (1.-grains.g)*.56*smoothstep(.55,.73,dust.g)*(1.-s.g));
			if (abs(lateral)<8.) {
				float aa = min(.34,fwidth(lateral)*.62);
				vec3 shifts = sin(vec3(dot(uv,vec2(.033,.069)),dot(uv,vec2(-.055,.041)),dot(uv,vec2(.081,-.037))));
				float wander = shifts.x*.46+shifts.y*.13;
				float offset = lateral + wander;
				float a = abs(abs(offset)-.86);
				float b = abs(abs(lateral-.77+shifts.y*.78)-.81);
				float e = abs(abs(lateral+1.21-shifts.z*.61)-.93);
				vec3 grooves = 1.-smoothstep(vec3(.058),vec3(.215+aa),vec3(a,b,e));
				wheel = clamp(dot(grooves,vec3(.82,.63,.45))+.25*(1.-smoothstep(.12,.64,a)),0.,1.)*cl2;
				// Break the compacted edges with fine, staggered tread impressions.
				float tread = sin(dot(uv,vec2(42.,29.))+abs(offset)*17.);
				float imprint = (1.-smoothstep(2.,10.,vdist))*(.25+.75*dust.g);
				c *= 1.-wheel*imprint*(tread*.09+(grains.r-.5)*.4);
				c *= 1.-wheel*(.13+.145*dust.b)-piste*(.105+.12*dust.r);
				c *= 1.+.105*smoothstep(4.,6.,edge)*(1.-smoothstep(6.,8.,edge));
			}
			if (wetness>.0) {
				pool = smoothstep(.69,.75,dust.r*.54+d1.g*.32+.24*wheel+.09*piste)
					*smoothstep(.987,.999,n.y)*cl2;
				if (pool>.01) {
					vec2 cell = uv*1.85;
					float age = fract(TIME*2.6+hash1(floor(cell)));
					vec2 q = fract(cell)-.5;
					float radius = length(q)-age*.46;
					vec2 ring = q*sin(radius*91.)*(1.-smoothstep(.01,.092,abs(radius)))*(1.-age);
					vec3 mirror = normalize(vec3(ring.x*.28,1.,ring.y*.28));
					vec3 ray = reflect(normalize(wpos-CAMERA_POSITION_WORLD),mirror);
					EMISSION = panorama(ray,.12)*pool*.72;
					c *= 1.-.84*pool;
					nd *= 1.-pool;
				}
			}
		}
	}
	float wind = smoothstep(.34,.99,n.y) * (1.-smoothstep(.13,.4,-n.x+.35*n.z+.22*(d1.g-.5)));
	c = mix(c, vec3(.41,.445,.49)*(.78+.38*d1.g), snow_cover*wind*(1.-.29*piste-.49*wheel));
	c *= 1.0 - .39 * wetness;
	ALBEDO = c * mix(0.46, 1.04, data.b);
	n = normalize(n + nd);
	AO = occ * (0.72 + 0.28 * n.y) * mix(0.6, 1.0, data.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0-.9*pool;
}
