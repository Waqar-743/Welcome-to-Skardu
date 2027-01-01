// Screen derivatives are taken before the road branches. All distances are metres.
// Layers in drift are turf, straw and streambed relief. Gravel carries value + signed normal.
uniform bool alpine = false;
uniform float sea_level = 0.;
uniform float verge = 3.5;
uniform float alpine_snow = .76;

void upland(vec3 pos, vec3 normal, vec2 uv_sat, vec4 land, vec2 track, float along,
		vec3 field, float dist, float edge_aa, float near_w, float domain,
		inout vec3 col, inout vec3 pert, inout float path, inout float pressed,
		inout float bank, inout float grain, inout float cover) {
	vec2 p = pos.xz;
	vec2 turn = mat2(vec2(.674,.739),vec2(-.739,.674))*p;
	vec3 orbit = texture(color_tex,uv_sat).rgb;
	// Phase warp each octave and fade minor variation before a whole field fits on screen.
	vec2 warp = texture(detail_tex,turn/491.).rg-.5;
	vec3 patchwork = (texture(detail_tex,turn/43.+warp*.39).rgb-.5)*(1.-.87*smoothstep(90.,465.,dist));
	vec3 small = (texture(detail_tex,p/8.6+.045*patchwork.rg+.62*warp).rgb-.5)*(1.-smoothstep(32.,127.,dist));
	vec3 broad = (field-.5)*(1.-.85*smoothstep(475.,1270.,dist))+vec3(warp.x,warp.y,warp.x)*.5;
	float above_sea = pos.y+sea_level;
	float exposure = 1.-normal.y + .057*broad.y + .021*patchwork.x;
	float crag = smoothstep(.022,.159,exposure);
	float rock = max(crag,smoothstep(.29,.83,land.b+.48*patchwork.x+.39*small.x));
	float grass = smoothstep(.08,.69,land.r+.41*patchwork.x+.28*small.y);
	float damp = smoothstep(.18,.77,land.g+.2*patchwork.y+.11*small.x);
	float bleach = clamp(.71-.65*grass+.79*broad.y+.64*patchwork.x+.47*small.y
			+.24*normal.x+.35*smoothstep(4210.,4580.,above_sea)-.4*damp,0.,1.);
	float scrape = smoothstep(.09,.64,rock+.4*small.x+.3*patchwork.y);
	vec3 turf = mix(vec3(.143,.177,.067),vec3(.297,.257,.121),bleach);
	vec3 granite = vec3(.194,.178,.155) * (.97+.37*patchwork.y+.52*broad.x);
	float lightness = max(.025,dot(orbit,vec3(.33,.5,.17)));
	// Keep the satellite's field boundaries and hue, especially as the close relief fades.
	vec3 tint = orbit*clamp(.175/lightness,.45,1.7);
	turf = mix(turf,tint,mix(.22,.68,smoothstep(75.,1100.,dist)));
	turf *= 1.+broad.x*.32+patchwork.y*.39+small.x*.41;
	float height = pos.y-track.g;
	float margin = height/max(.1,length(normal.xz))+.57*small.g+.41*patchwork.x;
	bank = domain*(1.-smoothstep(.1,1.18,margin));
	float gravel_bar = domain*(1.-smoothstep(.06,.74,height+.62*small.g+.47*patchwork.x+.3*small.r));
	float sandbar = max(gravel_bar,land.a);
	vec2 cliff_uv = vec2(p.x-p.y*.72,pos.y*.43+p.y*.128);
	vec3 veins = texture(detail_tex,cliff_uv/113.+field.gr*.038).rgb-.5;
	vec3 rills = texture(detail_tex,cliff_uv/847.+patchwork.xy*.012).rgb-.5;
	float snowline = smoothstep(4450.,4780.,above_sea+300.*broad.x+120.*patchwork.y-230.*crag);
	vec3 talus = mix(granite,tint,.29)*(1.+broad.y*.32+small.z*.27+.21*veins.y+.32*rills.r);
	talus *= .91+.38*texture(detail_tex,vec2(p.x+p.y*.71,pos.y*.47+p.y*.11)/405.+field.rg*.05).r;
	// Eroded ridgelines get two upright rock projections. Bound their
	// contribution with slope, so the meadow never turns into bare rock.
	if (crag>.025) {
		float blend = smoothstep(.16,.79,abs(normal.x)/(abs(normal.x)+abs(normal.z)+.001));
		vec2 slide = vec2(warp.x*.21,warp.y*.04);
		vec3 ew = ratio(vec2(pos.z,-pos.y)/116.+slide,3);
		vec3 ns = ratio(vec2(pos.x,-pos.y)/116.-slide,3);
		vec3 cut = mix(ns,ew,blend);
		talus *= mix(vec3(1.),clamp(cut,vec3(.46),vec3(1.57)),crag*.76);
		talus *= .88+.27*smoothstep(-.18,.21,rills.r);
	}
	col = mix(turf,talus,max(scrape,rock));
	col = mix(col,vec3(.57,.595,.634)*(1.+.19*veins.g+.17*rills.g),snowline);
	pert.xz += (veins.rg*.09+rills.rg*.18)*smoothstep(.016,.135,exposure);
	vec3 bed = vec3(.249,.203,.144) * (1.-.28*bank);
	col = mix(col,bed,sandbar);
	vec3 peat = vec3(.214,.161,.113)*(.91+.59*patchwork.g+.44*small.y);
	col = mix(col,peat,damp*(1.-.57*grass)*(1.-sandbar));
	vec3 dr = vec3(0.);
	vec3 gravel_chip = vec3(0.);
	float fill = 0.;
	if (near_w>.001) {
		float swap = smoothstep(-.15,.19,patchwork.r+.6*small.g);
		dr = mix(texture(drift,p/1.68).rgb,texture(drift,turn/2.31).rgb,swap)-.5;
		gravel_chip = mix(texture(gravel,p/1.36).rgb,texture(gravel,turn/1.11).rgb,swap)-.5;
		// The same two sample spaces break up stone patterns on the dry lake bed.
		float blades = mix(dr.r,dr.g,bleach);
		fill = mix(blades,mix(gravel_chip.r,dr.b,.73),max(rock,sandbar));
		col *= max(.23,1.+near_w*(fill*1.38+.38*small.g));
		pert.xz += near_w*(gravel_chip.gb*.46+vec2(small.xy)*.105);
	}
	float lat = track.r;
	float side = abs(lat);
	if (domain>.01 && side<verge+2.) {
		float weft = small.y*.41 + patchwork.r*.51 + .27*gravel_chip.r;
		float edge = side+weft*1.71+small.x*.72;
		path = domain*(1.-smoothstep(verge-.49-edge_aa,verge+.44+edge_aa,edge));
		float line = lat-.21*sin(dot(p,vec2(.11,.069)))-.26*patchwork.x;
		float rut = abs(line)-.84+.23*weft;
		float rut_aa = .065+edge_aa;
		pressed = (1.-smoothstep(.16-rut_aa,.36+rut_aa,abs(rut)))*path;
		float median = (1.-smoothstep(.14,.53+edge_aa,abs(line)+weft))
				*smoothstep(-.16,.09,patchwork.g+small.y*.43+.3*dr.r-.24*damp-.048);
		float gutter = smoothstep(1.34,verge,edge);
		float churned = smoothstep(.27,.79,land.g+small.r*.22+patchwork.g*.19);
		vec3 grit = mix(vec3(.314,.264,.205),vec3(.205,.181,.148),gutter);
		grit = mix(grit,peat*1.18,churned);
		grit = mix(grit,bed*1.24,gravel_bar);
		float corrugation = cos(along*TAU*2.+weft*.93)*smoothstep(.61,.91,land.b);
		float crown = smoothstep(.22,.3,abs(rut))*(1.-smoothstep(.32,.52,abs(rut)));
		grit *= (1.-pressed*(.245+churned*.10)*(1.-.62*gravel_bar)+.12*crown+.32*patchwork.r+.26*small.g);
		grit *= max(.21,1.+near_w*(mix(gravel_chip.r,dr.b,.17+.79*gravel_bar)
				*(1.45+gutter*.74+.65*gravel_bar-.52*pressed*(1.-gravel_bar)-.41*smoothstep(-.13,.22,patchwork.x))+.12*corrugation));
		col = mix(col,grit,path*(1.-median*.83*(1.-gravel_bar)));
		pert.xz += near_w*path*(gravel_chip.gb*(.77-.41*pressed)+small.rg*churned*.19);
	}
	grain = fill*.31;
	// A thin, irregular dusting on the meadow and two compacted ruts.
	float deposit = .07+(field.r-.5)*.55+.52*patchwork.x+.28*small.x-.69*fill;
	cover = alpine_snow*smoothstep(-.29,.29,deposit+.22*path-.39*pressed)*(1.-path*.26);
	col *= .82+.24*smoothstep(.27,.62,texture(detail_tex,p/3510.+TIME*vec2(.00068,.00021)).r);
}
