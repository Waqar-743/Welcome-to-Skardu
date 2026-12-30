shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://world/panorama.gdshaderinc"
uniform sampler2D gravel : filter_linear_mipmap_anisotropic, repeat_enable;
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
uniform sampler2D rally_mask : filter_linear, repeat_disable;              // signed metres from the centre of the piste, river level. No room for another texture in browsers.
const vec2 RALLY = vec2(2816.0, -5120.0);
global uniform float wetness;
global uniform float snow_cover;
uniform float fine = 1.0; // 0 on Low
varying vec2 wuv;
varying vec3 wpos;
varying float vdist;
// Paired wheel paths. xy = axle origin, zw = swept displacement.
// For each segment, age, left and right hit strength, half track.
uniform int churn_count = 0;
uniform vec4 churn_path[8];
uniform vec4 churn_hit[8];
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
	vec3 c = vec3(0.);
	vec3 nd = vec3(0.0);
	float occ = 1.0;
	float cl2 = 1.0 - smoothstep(70.0, 260.0, vdist);
	vec2 rock_uv = vec2(wpos.x+wpos.z*.74, wpos.y*.47+wpos.z*.18)/590.;
	vec3 strata = vec3(.5);
	// The near race surface fully replaces the satellite shading. Skip the valley scans,
	// plot boundaries and rock projections wherever their final weight is zero.
	if (rally < .999 || vdist > 390. || s.a > .10) {
		vec3 base = texture(color_tex, wuv).rgb;
		vec3 mul = vec3(1.);
		strata = texture(detail_tex,rock_uv + d1.rg*.046).rgb;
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
		c = base * clamp(mul, 0.25, 2.0);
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
		c *= 1. + mountain * (-.29 + (strata.r-.5)*.86 + (d1.g-.5)*.52);
		// Low alluvial slopes should not inherit the nearly white satellite exposures.
		float scree = smoothstep(.006,.074,1.-n.y) * (1.-smoothstep(190.,630.,wpos.y));
		float seams = texture(detail_tex,vec2(wpos.x*.74+wpos.z,wpos.y*.28+wpos.x*.13)/158.+strata.rg*.069).r;
		vec3 fan = vec3(.205,.19,.163)*(.64+.42*strata.g+.28*seams);
		c = mix(c,fan,scree*.71);
	}
	float shade = texture(detail_tex,wpos.xz/5700.+TIME*vec2(.00036,.00011)).r;
	c *= .79+.24*smoothstep(.31,.69,shade);
	float wheel = 0.;
	float piste = 0.;
	float pool = 0.;
	float powder = 0.;
	float soaked = 0.;
	vec3 light = vec3(0.);
	if (rally > .01) {
		vec2 uv = wpos.xz;
		vec3 dust = texture(detail_tex,uv/26.).rgb;
		float edge = abs(lateral) + (dust.g-.5)*1.18 + (d1.g-.5)*1.7;
		piste = 1.-smoothstep(3.45,6.1,edge);
		float grit = smoothstep(.32,.79,dust.r*.74+.33*d1.g-.12*s.g)*(1.-.69*s.g);
		float lee = smoothstep(.09,.4,n.x-.55*n.z);
		vec3 sand = mix(vec3(.384,.351,.283), vec3(.529,.483,.414), wetness);
		sand *= .891+.113*d1.r+.067*dust.g+.038*shade;
		sand *= 1.+clamp((n.x-.55*n.z)*.52,-.05,.075)*(1.-wetness);
		sand *= 1.-.085*grit-.22*lee;
		float fade = rally*(1.-smoothstep(390.,1270.,vdist))*(1.-smoothstep(.1,.69,s.a));
		c = mix(c,sand,fade);
		data.b = mix(data.b,.956,fade*.85);
		// Signed distance along the bank, using the same sloping river as
		// the water mesh. Limit capillary darkening to a narrow fringe.
		if (wpos.y < 21.) {
			float level = texture(rally_mask,(rq/2.+.5)/1537.).g;
			float grade = max(.065,length(n.xz)/max(.3,n.y));
			float shore = (wpos.y-level)/grade + (dust.g-.5)*.95;
			soaked = rally*(1.-smoothstep(.32,1.62,shore));
			// The satellite already darkens the bed. Blend towards wet sand
			// instead of multiplying those two shadows together.
			float bank = rally*(1.-smoothstep(1.7,5.,shore));
			c = mix(c,sand*(1.-.56*soaked),bank);
		}
		if (cl2 > .001) {
			vec2 coord = uv/3.74 + (d1.xy-.5)*.035;
			vec3 grains = texture(drift,coord).rgb;
			float chips = texture(gravel,uv/5.3).r-.502;
			float ripple = (grains.b-.5)*(1.-piste)*(1.-grit)*(1.-smoothstep(9.,38.,vdist));
			float grain = (grains.r-.5)*.68;
			grain += .092*(texture(detail_tex,uv/1.85).g-.5);
			powder = grain*.76+ripple*.24+smoothstep(.67,.94,grains.r)*.28;
			nd.xz += cl2*ripple*vec2(.24,.076);
			c *= 1.+cl2*(grain+ripple*.18+chips*(.65+grit*.93)*(1.-.55*s.g)
				-(1.-grains.g)*.38*smoothstep(.55,.73,dust.g)*(1.-s.g)*(1.-piste));
			c *= 1.-piste*(.062+.042*dust.r)*cl2;
			if (abs(lateral)<6. && vdist<66.) {
				// The gradient of the signed mask is the cross-track direction in world metres.
				vec2 dx = dFdx(uv), dy = dFdy(uv);
				vec2 perp = dFdx(lateral)*dy - dFdy(lateral)*dx;
				vec2 across = vec2(perp.y,-perp.x)*sign(dx.x*dy.y-dx.y*dy.x)/max(length(perp),.0000001);
				vec4 shifts = sin(vec4(dot(uv,vec2(.033,.069)),dot(uv,vec2(-.055,.041)),
						dot(uv,vec2(.081,-.037)),dot(uv,vec2(-.025,-.054))));
				vec4 offset = lateral + vec4(.1,-.83,1.26,-1.62)
					+ shifts*vec4(.52,.84,.89,1.06) + shifts.yzwx*.17;
				vec4 groove = abs(offset)-vec4(.84,.78,.9,.86);
				vec4 dist = abs(groove);
				float aa = min(.12,fwidth(lateral)*.54);
				float fade_rut = 1.-smoothstep(23.,60.,vdist);
				vec4 worn = smoothstep(vec4(.18),vec4(.76),dust.gbrg+.24*shifts.wxyz+.5*(grains.r-.5));
				vec4 gaps = smoothstep(vec4(.16),vec4(.6),
						texture(detail_tex,uv/8.).grbg+.17*shifts.zwxy);
				vec4 depth = (vec4(.21,.17,.11,.04)+.79*worn)*fade_rut*(.22+.78*gaps);
				vec4 rut = (1.-smoothstep(vec4(.093-aa),vec4(.143+aa),dist))*depth;
				wheel = min(1.,dot(rut,vec4(1.)));
				vec4 rim = (1.-smoothstep(vec4(.008),vec4(.061+aa),abs(dist-.117)))*depth;
				float slope = dot(rim,sign(groove)*sign(offset))/(1.+aa*27.);
				nd.xz -= across*clamp(slope,-1.,1.)*.31;
				float relief = dot(rim,vec4(.044)) - .067*wheel;
				if (wheel>.01 && vdist<9.) {
					// Use the dominant component of the tangent to keep chevrons crosswise.
					float along = abs(across.x)>.707 ? uv.y : uv.x;
					float chevron = sin(along*55.+dot(dist,rut)*37.+dust.b*2.);
					relief += wheel*chevron*.062*(1.-smoothstep(2.5,9.,vdist));
				}
				c *= 1.+relief;
				powder += relief*.65;
			}
			if (wetness>.0) {
				// World-locked puddle map. Match splash.gd depth_at even when the
				// close tyre grooves fade or oblique views choose coarser mip levels.
				vec2 sample26 = textureLod(detail_tex,uv/26.,0.).rg;
				float basin = textureLod(detail_tex,uv/173.,0.).g;
				float rim = abs(lateral)+(sample26.g-.5)*1.18+(basin-.5)*1.7;
				float road = 1.-smoothstep(3.45,6.1,rim);
				float hollow = sample26.r*.54+basin*.32+.095*(textureLod(detail_tex,uv/7.1,0.).g-.5);
				float crown = textureLod(detail_tex,uv/4.9+vec2(.17,.64),0.).r;
				hollow += road*(.073-.118*smoothstep(.28,.73,crown));
				pool = smoothstep(.567,.666,hollow)*smoothstep(.984,.999,n.y)*cl2;
				vec3 eye = normalize(wpos-CAMERA_POSITION_WORLD);
				float sheen = pow(1.-clamp(-dot(eye,n),0.,1.),4.);
				light += vec3(.076,.089,.107)*sheen*(.62+.54*dust.b);
				c *= 1.-.10*smoothstep(.54,.625,hollow);
				if (pool>.01) {
					float close = 1.-smoothstep(8.,23.,vdist);
					vec3 rain = vec3(0.);
					if (close>0.) rain = rain_impact(uv*1.34)*close;
					float churn = 0.;
					float ripple = 0.;
					for (int i=0;i<churn_count;i++) {
						vec4 path = churn_path[i];
						vec4 hit = churn_hit[i];
						vec2 dir = path.zw;
						vec2 q = uv-path.xy;
						vec2 cross_track = normalize(vec2(-dir.y,dir.x));
						float right = dot(q,cross_track);
						float strength = (right>0. ? hit.z : hit.y)*(1.-smoothstep(.24,2.65,hit.x));
						vec2 offset = q-cross_track*sign(right)*hit.w;
						vec2 delta = offset-dir*clamp(dot(offset,dir)/dot(dir,dir),0.,1.);
						float band = length(delta);
						churn = max(churn,strength*(1.-smoothstep(.085,.39+hit.x*.18,band)));
						float seed = fract(dot(path.xy,vec2(.76,.378))+sign(right)*.29);
						float ring = abs(length(offset-dir*(.26+.57*seed))-.08-hit.x*(.64+.34*seed));
						ripple = max(ripple,strength*(1.-smoothstep(.008,.049,ring)));
					}
					vec2 agitation = texture(detail_tex,uv/vec2(6.,4.)+TIME*vec2(-.11,.07)).gb-.5;
					vec2 slope = rain.xy*.09+agitation*(.033+.43*churn+.22*ripple);
					vec3 mirror = normalize(vec3(slope.x,1.,slope.y));
					vec3 ray = reflect(eye,mirror);
					vec3 sky = panorama(ray,.049+.53*churn)*(.68+.26*sheen);
					sky = mix(sky,vec3(.49,.51,.48)+agitation.x*.46,churn*.58);
					light = mix(light,sky+rain.z*.118+ripple*.092,pool);
					c *= 1.-.89*pool;
					nd *= 1.-pool;
				}
			}
		}
	}
	if (snow_cover>.0) {
		// Wind strips exposed faces. Noise can break their edges, but must
		// never open holes in snow lying on the plain or the piste shoulder.
		float wind = smoothstep(.61,.90,n.y+.06*(d1.g-.5));
		float scour = (1.-smoothstep(.76,.93,n.y))*smoothstep(.19,.49,-n.x+.35*n.z+.17*(d1.g-.5));
		float cover = wind*(1.-scour*.95)*(1.-.23*piste-.38*wheel)*(1.-soaked);
		vec3 fresh = vec3(.627,.626,.62)*(.93+.13*d1.g+powder-.07*rally);
		c = mix(c,fresh,cover);
	}
	c *= 1.-wetness*.285;
	if (wetness>.0) {
		// A broken cloud deck hanging across the dark rock, below the crests.
		vec3 line = normalize(wpos-CAMERA_POSITION_WORLD);
		vec2 fog_uv = vec2(atan(line.z,line.x)/TAU*3.,line.y*2.4) + TIME*vec2(.0016,0.);
		float veil = texture(detail_tex,fog_uv).r*.64 + texture(detail_tex,fog_uv*3.0).g*.36;
		float band = abs(line.y-.108-.12*(veil-.5));
		float bank = (1.-smoothstep(.004,.093,band))*smoothstep(.25,.73,veil)
				*smoothstep(1000.,2600.,vdist);
		c *= 1.-bank;
		light += vec3(.396,.442,.498)*bank;
	}
	EMISSION = light;
	ALBEDO = c * mix(0.58, 1.04, data.b);
	n = normalize(n + nd);
	AO = occ * (0.72 + 0.28 * n.y) * mix(0.6, 1.0, data.b);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 1.0-.9*pool;
}
