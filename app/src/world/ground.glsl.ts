import { FAR, NEAR } from '../map/ground.ts';
import { ROAD } from './bake.ts';
import { SKY_AT } from './sky.ts';
/** Layers of the two scan arrays made by tools/pack_ground.py: 0 wind ripples, 1 fine sand, 2 river pebbles, 3 cliff, 4 dry grass, 5 green grass, 6 cracked asphalt, 7 stony dirt, 8 mud, 9 snow.
 *  The scans only bring structure. Colours are set here, from the satellite picture and from what the ground is. */
export const GROUND_GLSL = /* glsl */`
uniform sampler2D uShade; uniform sampler2D uFarShade; uniform sampler2D uRoad; uniform sampler2DArray uColor; uniform sampler2DArray uRelief; uniform sampler2D uNoise; uniform sampler2D uSatellite; uniform sampler2D uLand;
varying vec3 vRay; varying vec3 vPos;
${SKY_AT}
struct Lay { vec3 c; float h; vec2 n; };
const mat2 TURN = mat2(.8,.6,-.6,.8);
vec2 gx, gy; // screen footprint in metres, taken once before any branch
// Small chips are slow at reads with given slopes. They get one level of detail between the long and the short side of the footprint.
#if FAST
Lay lay(float l, vec2 p, float size) { vec2 q = p/size, a = gx/size, b = gy/size; float m = abs(a.x*b.y-a.y*b.x), e = max(dot(a,a),dot(b,b)); float lod = .5*log2(max(mix(e,m,.62),1e-12))+TEX; vec4 c = textureLod(uColor,vec3(q,l),lod); vec4 r = textureLod(uRelief,vec3(q,l),lod);
#else
Lay lay(float l, vec2 p, float size) { vec2 q = p/size; vec4 c = textureGrad(uColor,vec3(q,l),gx/size,gy/size); vec4 r = textureGrad(uRelief,vec3(q,l),gx/size,gy/size);
#endif
  Lay o; o.c = c.rgb*2.; o.h = c.a; o.n = vec2(r.r,-r.a)*2.-vec2(1.,-1.); return o; }
/** Two turned copies at different sizes, swapped by soft noise: the eye finds no repeat. */
Lay lay2(float l, vec2 p, float size, float pick) { Lay a = lay(l,p,size); vec2 kx = gx, ky = gy; gx = TURN*gx; gy = TURN*gy; Lay b = lay(l,TURN*p+37.,size*1.43); gx = kx; gy = ky; b.n = b.n*TURN; float k = smoothstep(.42,.58,pick+(b.h-a.h)*.25); a.c = mix(a.c,b.c,k); a.h = mix(a.h,b.h,k); a.n = mix(a.n,b.n,k); return a; }
/** One falling drop per cell: a single ring that runs outward and dies. */
vec2 drop(vec2 p, float o) { vec2 c = floor(p); vec3 h = fract(sin(vec3(dot(c,vec2(127.1,311.7)),dot(c,vec2(269.5,183.3)),dot(c,vec2(419.2,371.9)))+o)*43758.5453); float t = fract(uTime*1.1+h.x+o); vec2 d = fract(p)-.3-.4*h.yz; float l = length(d)+1e-4, w = l-t*.30; return d/l*sin(w*75.)*exp(-w*w*900.)*(1.-t)*.30; }
float band(float d, float w, float aa) { return 1.-smoothstep(w-aa,w+aa,abs(d)); }
vec3 dayAlbedo(vec3 sat) { float l = dot(sat,vec3(.3,.55,.15)); return sat*(.30*pow(max(l,.004)/.3,.8)/max(l,.004)); }

void main() {
  vec2 p = vPos.xz; float dist = length(vRay); gx = dFdx(p); gy = dFdy(p); float eye = cameraPosition.y;
  vec2 q = p-vec2(${NEAR.x}.,${NEAR.z}.); float inner = smoothstep(4.,70.,min(min(q.x,q.y),${NEAR.size}.-max(q.x,q.y)));
  vec4 sh = vec4(.5,.5,1.,1.); if (inner < 1.) sh = texture(uFarShade,(p+${FAR.half}.)/${FAR.cell}./${FAR.n}.+.5/${FAR.n}.); if (inner > 0.) sh = mix(sh,texture(uShade,(q*.5+.5)/${NEAR.n}.),inner);
  vec2 n2 = sh.rg*2.-1.; vec3 N = normalize(vec3(n2.x,sqrt(max(.01,1.-dot(n2,n2))),n2.y)); float steep = 1.-N.y;
  vec4 road = vec4(60.,-200.,1.,0.); if (inner > 0.) road = texture(uRoad,(q/${ROAD.cell}.+.5)/${ROAD.n}.); float side = abs(road.x); float aaRoad = fwidth(road.x);
  vec2 uvSat = (p+${FAR.half}.)/16384.; vec3 sat = texture(uSatellite,uvSat).rgb; vec4 land = texture(uLand,uvSat);
  vec4 big = texture(uNoise,p/1900.), mid = texture(uNoise,p/211.+.3), small = mix(vec4(.5),texture(uNoise,p/23.),1.-smoothstep(160.,520.,dist)); mid = mix(vec4(.5),mid,1.-.8*smoothstep(1500.,5000.,dist));
  float near1 = 1.-smoothstep(55.,210.,dist), near2 = 1.-smoothstep(14.,60.,dist);
  vec3 alb; vec2 dn = vec2(0.); float spec = 0., gloss = .2, cavity = 1., wetness = uWet*.7, lieSnow = uSnow; float sheen = 0.; float sunny = mix(sh.a,1.,step(.5,uWet+uSnow)*.8);
  float above = vPos.y-road.y; // metres over the water table

  // --- bare rock: every slope too steep for sand or soil, and the mountains all around
  float cliff = smoothstep(.16,.34,steep+(mid.r-.5)*.16+(small.g-.5)*.07);
  vec3 satA = dayAlbedo(sat);
#if MAP == 0
  float mountain = smoothstep(.055,.17,steep+(mid.g-.5)*.07)*(1.-inner*.55); cliff = max(cliff*.999,mountain*smoothstep(25.,160.,vPos.y+40.*(mid.r-.5)));
#endif
  vec3 rockC = vec3(.215,.19,.165)*(.75+.5*big.g); rockC = mix(rockC, satA*.92, .55);
  vec2 rn = vec2(0.); vec3 rockN = vec3(0.); float rockH = .5;
  if (cliff > .01) {
    vec3 w = abs(N); bool xFace = w.x > w.z; vec2 f = xFace ? vec2(vPos.z,-vPos.y) : vec2(vPos.x,-vPos.y); f += (mid.rg-.5)*9.;
    vec3 dx3 = dFdx(vPos), dy3 = dFdy(vPos); gx = xFace ? vec2(dx3.z,-dx3.y) : vec2(dx3.x,-dx3.y); gy = xFace ? vec2(dy3.z,-dy3.y) : vec2(dy3.x,-dy3.y);
    float pk = texture(uNoise,f/170.+.2).g; f += (texture(uNoise,f/900.).rg-.5)*60.; Lay a = lay2(3.,f,88.,pk), b = lay(3.,TURN*f,13.), huge = lay(3.,f.yx*vec2(1.,-1.),510.); float mids = 1.-smoothstep(350.,1900.,dist); a.c = mix(vec3(1.),a.c,mids)*mix(vec3(1.),huge.c,.55); a.n = a.n*mix(.25,1.,mids)+huge.n.yx*.5; a.h = mix(huge.h,a.h,mids); float far = 1.-smoothstep(2500.,9000.,dist);
    // bands of harder and softer stone with gullies running down between ribs
    float strata = texture(uNoise,vec2(f.x/900.+big.r*.3,(f.y+f.x*.18)/210.)).a, rib = texture(uNoise,vec2(f.x/310.+mid.r*.1,f.y/1900.)).a;
    rockC *= mix(vec3(1.),a.c,.85*far)*mix(vec3(1.),b.c,.65*near1)*(.62+.5*strata)*(.68+.55*rib); rn = a.n*.95*far+b.n*.75*near1; rockH = a.h;
    rockN = xFace ? vec3(0.,-rn.y,rn.x) : vec3(rn.x,-rn.y,0.); rockN += (xFace ? vec3(0.,0.,1.) : vec3(1.,0.,0.))*(rib-.5)*.9; gx = dFdx(p); gy = dFdy(p);
    cavity = mix(1.,.55+.6*a.h,far);
  }
#if MAP == 0
  // --- cold desert: pale river sand, wind ripples, pebble fans in the hollows
  float pale = clamp(dot(satA,vec3(.33))*3.1,.55,1.25);
  vec3 sand = vec3(.545,.455,.345)*mix(1.,pale,.55); sand *= .93+.16*big.r; sand = mix(sand, sand*vec3(.93,.97,1.06), smoothstep(.45,.8,mid.b));
  float lee = smoothstep(-.02,.22,dot(N.xz,vec2(.86,.51))); // the sheltered side is smoother and a little darker
  float flatW = 1.-smoothstep(.006,.05,steep); float pebble = flatW*smoothstep(.52,.72,mid.r*.62+small.r*.38+(big.b-.5)*.5)*smoothstep(4.,9.,side);
  float wave = 1.;
  if (near1 > 0.) {
    vec2 wind = mat2(.86,-.51,.51,.86)*p; vec2 kx = gx, ky = gy; gx = mat2(.86,-.51,.51,.86)*gx; gy = mat2(.86,-.51,.51,.86)*gy;
    vec2 bend = (small.rg-.5)*.9+(mid.rg-.5)*6.; Lay r = lay(0.,wind.yx+bend,6.2); gx = kx; gy = ky; r.n = vec2(r.n.y,r.n.x)*mat2(.86,-.51,.51,.86);
    float ripple = near1*(1.-pebble)*(1.-.75*lee)*smoothstep(.25,.6,mid.g+.25*(1.-flatW))*smoothstep(${'HALF_WIDTH'}+.5,${'HALF_WIDTH'}+4.,side);
    dn += r.n*.72*ripple; sand *= mix(1., .87+.25*r.h, ripple*.9);
#if DETAIL > 0
    Lay g = lay2(1.,p,2.3,small.b); sand *= mix(vec3(1.),g.c,.8*near2); dn += g.n*.8*near2*(1.-pebble);
#endif
    if (pebble > .01) { Lay s = lay(2.,p,3.1); float k = pebble*smoothstep(.25,.6,s.h+pebble-.45)*near1; sand = mix(sand, vec3(.43,.385,.33)*mix(vec3(1.),s.c,.8), k); dn += s.n*k*1.1; cavity *= mix(1.,.6+.5*s.h,k); }
  }
  // long low dunes-on-dunes that catch the evening sun
  float w1 = sin(dot(p,vec2(.86,.51))*.72+mid.r*12.+small.r*2.), w2 = sin(dot(p,vec2(.95,.31))*.19+big.g*26.+mid.g*5.); float wa = 1.-smoothstep(150.,420.,dist), wb = 1.-smoothstep(600.,1500.,dist);
  float openSand = (1.-pebble)*smoothstep(8.,16.,side)*inner; dn += vec2(.86,.51)*w1*.055*wa*openSand + vec2(.95,.31)*w2*.06*wb*openSand;
  sand = mix(sand, vec3(.30,.27,.235)*(.7+.6*mid.r), .55*smoothstep(.55,.85,mid.a*.5+big.a*.5)*(1.-inner*.6)*flatW);
  alb = mix(satA*1.12, sand, max(inner*.9, land.g*.75)); alb = mix(alb, satA*vec3(.95,1.02,.8), (1.-inner)*smoothstep(.3,.6,land.r)*.9);
  sheen = .5*(1.-cliff);
  // --- road: sun-bleached asphalt, sanded edges, tyre lines, some paint left
  float edge = side+(small.r-.5)*1.1+(small.b-.5)*.6+(mid.g-.5)*.6; float tar = inner*(1.-smoothstep(${'HALF_WIDTH'}-.75-aaRoad,${'HALF_WIDTH'}+.45+aaRoad,edge));
  if (tar > .002) {
    Lay t = lay2(6.,p,5.3,mid.b); vec3 c = vec3(.172,.166,.160)*(.86+.3*mid.r); c *= mix(vec3(1.),t.c,.85*near1+.15);
#if DETAIL > 0
    Lay grit = lay(7.,p,1.9); c *= mix(vec3(1.),grit.c,.35*near2); dn = mix(dn, t.n*.5*near1+grit.n*.35*near2, tar);
#endif
    float lane = band(abs(road.x+.5*sin(dot(p,vec2(.021,.017))))-1.45,.34,.35+aaRoad); c *= 1.-.20*lane*(.5+.7*small.r);
    float s = atan(road.w,road.z)*3.8197; float aaS = fwidth(s) > 6. ? 1. : fwidth(s)+.02; float worn = smoothstep(.28,.52,small.r*.5+small.b*.5+(mid.r-.5)*.5)*(.4+.6*t.h);
    float paint = band(road.x,.075,.02+aaRoad)*band(s,3.,aaS)*min(1.,.15/(.02+aaRoad)) + band(side-${'HALF_WIDTH'}+.72,.06,.02+aaRoad)*min(1.,.12/(.02+aaRoad))*.8; c = mix(c, vec3(.60,.58,.53), paint*worn*.8);
    // sand blown over the road in tongues, thicker at the verge
    float blown = smoothstep(.60,.86,small.g*.45+mid.r*.35+.38*smoothstep(1.2,${'HALF_WIDTH'}+.3,side)+(t.h-.5)*.2); vec3 film = mix(c, sand*.96, .08+.10*mid.g);
    alb = mix(alb, mix(film, sand, blown*.92), tar); cavity = mix(cavity,1.,tar); sheen *= 1.-tar*.9; spec = tar*(1.-blown)*.10; gloss = .35; lieSnow *= 1.-tar*(.22+.62*lane*(.6+.5*small.g));
    wetness = mix(wetness,uWet,tar);
  }
  float snowline = smoothstep(1500.,2150.,vPos.y+520.*(big.r-.5)+300.*(mid.r-.5)-900.*steep);
#else
  // --- high plateau: cushions of grass, peat, gravel bars, granite
  float green = smoothstep(.06,.55,land.r+(mid.r-.5)*.35+(small.g-.5)*.2); float damp = smoothstep(.15,.7,land.g+(mid.g-.5)*.3); float stony = smoothstep(.34,.8,land.b+(mid.b-.5)*.55+(small.r-.5)*.35+steep*2.2);
  float straw = smoothstep(.25,.85,.62-.45*green+(big.g-.5)*.9+(mid.r-.5)*.7-.3*damp);
  vec3 grassC = mix(vec3(.122,.140,.058),vec3(.300,.250,.120),straw); grassC = mix(grassC, satA*vec3(1.02,1.,.9), mix(.25,.7,smoothstep(120.,1500.,dist))); grassC *= .8+.42*mid.b;
  vec3 stoneC = vec3(.27,.25,.225)*(.8+.4*big.r); vec3 soil = vec3(.205,.158,.112)*(.8+.45*mid.g);
  Lay gr = lay2(4.,p,2.6,small.b); 
#if DETAIL > 0
  Lay gg = lay(5.,TURN*p,1.9); gr.c = mix(gr.c,gg.c,.55*(1.-straw)); gr.n = mix(gr.n,gg.n,.5); gr.h = mix(gr.h,gg.h,.5);
#endif
  Lay st = lay(7.,p,2.9);
  grassC *= mix(vec3(1.),gr.c*(.55+.9*gr.h),near1); stoneC *= mix(vec3(1.),st.c,near1); soil *= mix(vec3(1.),st.c,.6*near1);
  float bare = smoothstep(.55,.72,mid.a*.45+small.r*.4+steep*.9+(st.h-.5)*.35-green*.14); vec3 g0 = mix(grassC, soil, bare*.8); float sk = smoothstep(.35,.65,stony+(st.h-gr.h)*.5*near1);
  alb = mix(g0, stoneC, sk); dn += mix(gr.n*1.1, st.n*1.1, max(sk,bare*.8))*near1; cavity *= mix(1.,.55+.75*mix(gr.h,st.h,sk),near1*.8);
  alb = mix(satA*vec3(1.,1.,.92), alb, mix(.55,1.,inner)*(1.-.6*smoothstep(700.,3500.,dist)));
  // wet shore and gravel banks around the lake and the streams
  if (above < 6.) { float bar = 1.-smoothstep(.15,1.3,above+(small.r-.5)*1.1+(mid.r-.5)*.8); Lay pb = lay(2.,p,2.4); vec3 pc = vec3(.32,.295,.262)*mix(vec3(1.),pb.c,.9*near1+.1); alb = mix(alb,pc,bar); dn = mix(dn,pb.n*near1,bar); float shore = 1.-smoothstep(.02,.35,above); alb *= 1.-.45*shore; wetness = max(wetness,shore); cavity = mix(cavity,.65+.5*pb.h,bar*near1); }
  // --- jeep track: two pressed ruts, a worn middle, stones at the side, real mud where the stage has it
  float edge = side+(small.r-.5)*1.7+(small.b-.5)*1.1; float path = inner*(1.-smoothstep(${'HALF_WIDTH'}-.9-aaRoad,${'HALF_WIDTH'}+.7+aaRoad,edge));
  if (path > .002) {
    float centre = road.x+.28*sin(dot(p,vec2(.06,.043))); float rut = band(abs(centre)-.95,.30,.28+aaRoad); float mud = .9*smoothstep(.35,.95,damp+.25*(small.g-.5)); Lay md = lay(8.,p,3.3);
    vec3 dirt = vec3(.315,.262,.198)*(.82+.36*mid.r)*mix(vec3(1.),st.c,.85*near1); dirt = mix(dirt, vec3(.205,.165,.122)*mix(vec3(1.),md.c,.6*near1), mud); dirt *= 1.-.24*rut; float tuft = band(centre,.34,.3+aaRoad)*smoothstep(.48,.66,small.b*.6+gr.h*.4)*(1.-mud);
    dirt = mix(dirt, grassC*.95, tuft); alb = mix(alb,dirt,path); dn = mix(dn, mix(st.n*.9,md.n*1.2,mud)*near1*(1.-.5*rut), path); cavity = mix(cavity,.7+.45*mix(st.h,md.h,mud),path*near1); wetness = max(wetness,path*mud*.55); lieSnow *= 1.-path*(.2+.65*rut);
  }
  float snowline = smoothstep(560.,860.,vPos.y+190.*(big.r-.5)+120.*(mid.r-.5)-260.*steep); sheen = .18*(1.-cliff);
  rockC = mix(rockC, vec3(.20,.19,.18)*(.7+.6*rockH), .4);
#endif
  alb = mix(alb, rockC, cliff); vec3 n = normalize(N+vec3(dn.x,0.,dn.y)*(1.-cliff)+rockN*cliff*.8);
  // old snow on the summits keeps to ledges; fresh snow in the snow weather lies everywhere but on walls
  float ledge = smoothstep(.10,.42,n.y-.35*steep+(rockH-.5)*.35); float snow = max(snowline*ledge, lieSnow*smoothstep(.62,.86,N.y+(small.r-.5)*.14+(mid.r-.5)*.1)*smoothstep(-.05,.75,above+(small.r-.5)*.9+(mid.g-.5)*.5));
  if (snow > .01) { vec3 c = vec3(.80,.82,.86); if (near1 > 0.) { Lay s = lay2(9.,p,5.,mid.b); c *= mix(vec3(1.),s.c,.6*near1); n = normalize(mix(n,normalize(N+vec3(s.n.x,0.,s.n.y)*.7*near1),snow)); } alb = mix(alb,c,snow); cavity = mix(cavity,1.,snow); sheen = mix(sheen,.25,snow); wetness *= 1.-snow; }

  // --- rain: dark soaked ground, puddles in the hollows of the road
  float pool = 0.;
  if (wetness > .01) {
    alb *= mix(1.,.56,wetness); gloss = mix(gloss,.55,wetness); spec = max(spec,wetness*.25);
#if MAP == 0
    pool = uWet*tar*smoothstep(.50,.60,small.r*.55+mid.g*.45)*smoothstep(.02,.004,steep);
#else
    pool = uWet*path*smoothstep(.49,.60,small.r*.5+mid.g*.3+.24*band(abs(road.x)-.95,.32,.3))*smoothstep(.05,.01,steep);
#endif
    if (pool > 0.) { vec2 r = (drop(p*1.9,0.)+drop(p*2.7+.4,.37))*near2; n = normalize(mix(n,vec3(r.x,1.,r.y),pool)); alb *= 1.-.75*pool; cavity = mix(cavity,1.,pool); }
  }
  // --- light
  float shadow = 1.;
#ifdef USE_SHADOWMAP
  shadow = getShadowMask();
#endif
  float cloud = smoothstep(.34,.66,texture(uNoise,p/6100.+uTime*vec2(.00042,.0002)).r); sunny *= mix(.52,1.,mix(1.,cloud,1.-uWet));
  vec3 V = -vRay/dist; float ndl = dot(n,uSun); float lit = max(ndl,0.);
  // loose grains scatter light back: flatter shading and a warm rim against the sun
  lit = mix(lit, lit*.75+.25*sqrt(lit), sheen); vec3 sun = uSunColor*min(sunny,1.)*shadow*smoothstep(-.02,.10,dot(N,uSun));
  float ao = mix(.30,1.,sh.b)*mix(1.,cavity,.8); vec3 c = alb*(sun*lit + skyLight(n)*ao);
  float rim = pow(1.-max(dot(n,V),0.),4.); c += alb*sun*sheen*rim*pow(max(dot(-V,uSun),0.),3.)*1.1;
  vec3 H = normalize(V+uSun); float pw = exp2(2.+9.*gloss); c += sun*spec*lit*pow(max(dot(n,H),0.),pw)*(pw+8.)*.04;
#if DETAIL > 0
  if (near2 > 0. && sheen > .1) { vec2 g = floor(p*38.); float s = fract(sin(dot(g,vec2(127.1,311.7)))*43758.5453); float tw = fract(s*57.+dot(vRay,vec3(.9,1.7,1.1))*.35); c += sun*step(.992-.004*snow,s)*smoothstep(.9,1.,tw)*near2*near2*lit*(snow > .5 ? 2.2 : .75); }
#endif
  if (wetness+pool > .02) { vec3 R = reflect(-V,normalize(mix(N,n,.35+.3*(1.-pool)))); R.y = abs(R.y)+.01; float f = .02+.98*pow(1.-max(dot(n,V),0.),5.); c += skyAt(R)*f*max(pool,wetness*gloss*.35)*mix(.6,1.,sh.b); }
  gl_FragColor = vec4(grade(haze(c,vRay,eye)),1.);
}`;
