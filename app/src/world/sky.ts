import { Color, DataUtils, HalfFloatType, LinearFilter, Mesh, NearestFilter, PlaneGeometry, PMREMGenerator, RepeatWrapping, RGBAFormat, Scene, ShaderMaterial, SphereGeometry, type Texture, Vector3, WebGLRenderTarget, type WebGLRenderer } from 'three';
import type { Hour, MapId, Weather } from '../core/types.ts';
import { ScreenPass } from '../gfx/screen.ts';
import { COMMON, U, shared } from '../gfx/shared.ts';
import { noise3d } from './noise.ts';

/** Sun height and compass direction (degrees from north, clockwise) in late October. */
const SUN: Record<Hour, [number, number]> = { morning: [17, 124], noon: [41, 188], evening: [12.5, 238] };
/** cover: share of the sky under cloud, thick: density, high: thin ice clouds, mist: extra haze, dark: how much the cloud deck takes from the sun */
const MOOD: Record<Weather, { cover: number; thick: number; high: number; haze: number; sun: number }> = {
  clear: { cover: .56, thick: 1, high: .5, haze: 1, sun: 1 }, rain: { cover: .93, thick: 1.5, high: 0, haze: 5.5, sun: .10 }, snow: { cover: .80, thick: 1.1, high: .2, haze: 4.2, sun: .3 } };
const S = 10;                                  // strength of the sun above the air
const RAYLEIGH = [5.8e-6, 13.5e-6, 33.1e-6], MIE = 5e-6, GROUND = 6360e3, TOP = 6420e3;

/** Where the sky texture stores a direction: more rows near the horizon, where the mountains stand. */
export const SKY_AT = /* glsl */`
uniform sampler2D uSky;
vec2 skyUv(vec3 d) { return vec2(atan(d.z,d.x)*.15915494+.5, sqrt(max(asin(clamp(d.y,-1.,1.))+.05,0.)/1.6207963)); }
vec3 skyAt(vec3 d) { vec2 q = skyUv(d); vec2 g = vec2(1./2048.,1./768.); return textureGrad(uSky,q,vec2(g.x,0.),vec2(0.,g.y)).rgb; }
`;
const BAKE = /* glsl */`
precision highp float; precision highp sampler3D;
varying vec2 vUv; uniform vec3 sun; uniform float altitude; uniform sampler3D uNoise; uniform float cover; uniform float thick; uniform float high; uniform float grey; uniform vec3 sunLight; uniform vec3 under; uniform vec2 shift;
const vec3 RAY = vec3(5.8e-6,13.5e-6,33.1e-6); const float MIE = 5e-6; const float R = 6360e3; const float TOP = 6420e3;
float leave(vec3 p, vec3 d, float r) { float b = dot(p,d), c = dot(p,p)-r*r, h = b*b-c; return h < 0. ? -1. : -b+sqrt(h); }
vec2 deep(vec3 p, vec3 d) { float l = leave(p,d,TOP)/5.; vec2 o = vec2(0.); for (int i=0;i<5;i++) { float h = length(p+d*(float(i)+.5)*l)-R; o += exp(-max(h,0.)/vec2(8000.,1200.))*l; } return o; }
vec3 air(vec3 d) {
  vec3 p = vec3(0.,R+altitude,0.); float l = min(leave(p,d,TOP), 4.5e5)/18.; vec2 sum = vec2(0.); vec3 r = vec3(0.), m = vec3(0.);
  for (int i=0;i<18;i++) { vec3 q = p+d*(float(i)+.5)*l; vec2 o = exp(-max(length(q)-R,0.)/vec2(8000.,1200.))*l; sum += o; vec2 s = deep(q,sun); vec3 t = exp(-(RAY*(sum.x+s.x)+MIE*1.1*(sum.y+s.y))); r += t*o.x; m += t*o.y; }
  float mu = dot(d,sun), g = .78; float pr = .0596831*(1.+mu*mu)+.045, pm = .1193662*(1.-g*g)*(1.+mu*mu)/((2.+g*g)*pow(1.+g*g-2.*g*mu,1.5));
  return ${S.toFixed(1)}*(r*RAY*pr*1.45 + m*MIE*pm) + vec3(.010,.013,.02);
}
float hg(float mu, float g) { return .0795775*(1.-g*g)/pow(1.+g*g-2.*g*mu,1.5); }
const float LOW = 1500., HIGH = 4300.;
float cloud(vec3 p, bool fine) {
  float h = (p.y-LOW)/(HIGH-LOW); if (h < 0. || h > 1.) return 0.;
  vec2 w = p.xz+shift; float field = textureLod(uNoise,vec3(w/46000.,.31),0.).r*.62 + textureLod(uNoise,vec3(w/17000.,.77),0.).r*.38;
  float c = smoothstep(1.-cover-.05,1.-cover+.34,field);
  float shape = smoothstep(0.,.10,h)*(1.-smoothstep(.35+.5*c,1.,h));
  float n = textureLod(uNoise,p/vec3(7200.,5200.,7200.),0.).r;
  float d = n*shape - (1.-c)*.62 - .16; if (d <= 0. ) return 0.;
  if (fine) { vec3 q = p/vec3(1500.,1300.,1500.); q += .25*textureLod(uNoise,p/3100.,0.).g; float e = textureLod(uNoise,q,0.).g*.65 + textureLod(uNoise,q*2.7,0.).g*.35; d -= (1.-e)*.24*(1.-d)*mix(1.3,.75,h); }
  return max(d,0.)*thick;
}
void main() {
  float e = vUv.y*vUv.y*1.6207963-.05, a = (vUv.x-.5)*6.2831853; vec3 d = vec3(cos(e)*cos(a),sin(e),cos(e)*sin(a));
  vec3 dd = normalize(vec3(d.x,max(d.y,.002),d.z)); vec3 sky = air(dd); float mu = dot(dd,sun);
  // ice clouds: long combed streaks
  if (high > 0.) { vec2 p = dd.xz/(dd.y+.12); vec2 w = mat2(.83,.56,-.56,.83)*p; w += .16*(texture(uNoise,vec3(p*.13,.5)).rg-.5); float c = texture(uNoise,vec3(w*vec2(.055,.33),.12)).r*.6 + texture(uNoise,vec3(w*vec2(.16,1.3),.63)).g*.28 + texture(uNoise,vec3(w*vec2(.6,3.1),.4)).r*.18; c = smoothstep(.50,.86,c)*smoothstep(.02,.25,dd.y)*high; sky = mix(sky, sky*.55 + sunLight*(.22+1.6*hg(mu,.6)), c*.62); }
  float through = 1.; vec3 light = vec3(0.); float y = max(dd.y,.004); const float EARTH = 6.4e6;
  float t0 = (sqrt(EARTH*EARTH*y*y+2.*EARTH*LOW)-EARTH*y), t1 = (sqrt(EARTH*EARTH*y*y+2.*EARTH*HIGH)-EARTH*y); t1 = min(t1, t0+26000.);
  float fade = exp(-t0/62000.); 
  if (fade > .01) {
    float dt = (t1-t0)/64.; float t = t0+dt*fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453);
    float phase = mix(hg(mu,.72),hg(mu,-.18),.45)*1.0;
    vec3 top = air(vec3(0.,1.,0.))*1.25 + sunLight*.045;
    for (int i=0;i<64;i++) {
      vec3 p = dd*t; p.y += dot(p.xz,p.xz)/(2.*EARTH); float n = cloud(p,true);
      if (n > .002) {
        float s = 0.; float st = 130.; vec3 q = p; for (int k=0;k<6;k++) { q += sun*st; s += cloud(q,k<2)*st; st *= 1.55; }
        float h = clamp((p.y-LOW)/(HIGH-LOW),0.,1.); float od = s*.0105;
        // several scattering orders, each softer than the last
        vec3 lit = sunLight*12.566*( exp(-od)*phase + .55*exp(-od*.45)*mix(.0795775,phase,.45) + .33*exp(-od*.18)*.0795775 )*.62;
        vec3 amb = mix(under, top, .25+.75*h)*(.55+.45*h);
        float ex = n*.0165*dt; float keep = exp(-ex); light += through*(1.-keep)*(lit*(1.-.45*exp(-n*14.)) + amb); through *= keep; if (through < .012) { through = 0.; break; }
      }
      t += dt;
    }
  }
  light = light/max(1.-through,1e-3); vec3 far = mix(air(normalize(vec3(dd.x,.06,dd.z))), light, fade);
  vec3 o = mix(sky, far, (1.-through)*smoothstep(-.01,.03,d.y)*min(1.,fade*1.6)); gl_FragColor = vec4(mix(o, dot(o,vec3(.3,.5,.2))*vec3(.95,1.,1.07), grey), 1.);
}`;

export class Sky {
  readonly direction = new Vector3(); readonly target: WebGLRenderTarget; readonly mesh: Mesh; environment: Texture | null = null;
  private static volume: ReturnType<typeof noise3d> | null = null; private readonly uniform = { value: null as Texture | null };
  get texture(): { value: Texture | null } { return this.uniform; }
  constructor() {
    this.target = new WebGLRenderTarget(2048, 768, { type: HalfFloatType, format: RGBAFormat, minFilter: LinearFilter, magFilter: LinearFilter, wrapS: RepeatWrapping, depthBuffer: false, generateMipmaps: false }); this.uniform.value = this.target.texture;
    const m = new ShaderMaterial({ uniforms: { ...shared(), uSky: this.uniform, uDisc: { value: 1 } }, depthWrite: false,
      vertexShader: 'varying vec3 vDir; void main() { vec4 p = vec4(position.xy,1.,1.); mat4 ip = inverse(projectionMatrix); vec3 v = (ip*p).xyz; vDir = v*mat3(viewMatrix); gl_Position = p.xyww; }',
      fragmentShader: `${COMMON}${SKY_AT} varying vec3 vDir; uniform float uDisc;
void main() { vec3 d = normalize(vDir); vec3 c = skyAt(d); float mu = dot(d,uSun);
  c += uSunColor*uDisc*(smoothstep(.99988,.99999,mu)*26. + .9*pow(max(mu,0.),5000.) + .20*pow(max(mu,0.),700.) + .05*pow(max(mu,0.),70.));
  // the far air closes the gap between the last mountains and the sky
  float low = exp(-max(d.y,0.)*26.); c = mix(c, uHazeColor + uHazeSun*uHaze.z*.35*pow(max(mu,0.),3.), low*.55*min(1.,uHaze.x/2.2e-5*.5));
  c = grade(c); float n = fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715)))); gl_FragColor = vec4(c+(n-.5)/320., 1.); }` });
    this.mesh = new Mesh(new PlaneGeometry(2, 2), m); this.mesh.frustumCulled = false; this.mesh.renderOrder = 50;
  }
  /** Paints the sky of one hour and weather and derives every other light value of the scene from it. */
  async bake(r: WebGLRenderer, map: MapId, hour: Hour, weather: Weather): Promise<void> {
    const [el, az] = SUN[hour].map(v => v * Math.PI / 180) as [number, number], mood = MOOD[weather], altitude = map === 'deosai' ? 4150 : 2250; this.direction.set(Math.sin(az) * Math.cos(el), Math.sin(el), -Math.cos(az) * Math.cos(el));
    const grey = weather === 'clear' ? 0 : .75, soft = (c: number[]) => { const l = (c[0]! + c[1]! + c[2]!) / 3; return c.map(v => v + (l * (v === c[2] ? 1.04 : 1) - v) * grey); }, through = soft(transmit(el, altitude)), cloudSun = soft(transmit(el, altitude + 3000)); Sky.volume ??= noise3d(); const V = (c: number[], k = 1) => new Vector3(c[0]! * k, c[1]! * k, c[2]! * k), up = Math.sin(el);
    const pass = new ScreenPass(BAKE, { sun: { value: this.direction }, altitude: { value: altitude }, uNoise: { value: Sky.volume }, cover: { value: map === 'deosai' && weather === 'clear' ? .64 : mood.cover }, thick: { value: mood.thick }, high: { value: mood.high }, grey: { value: grey },
      sunLight: { value: V(cloudSun, S / Math.PI) }, under: { value: V(map === 'deosai' ? [.07, .085, .07] : [.14, .12, .10], S / Math.PI * .5 * (up + .25)) }, shift: { value: map === 'deosai' ? { x: 9000, y: 31000 } : { x: 22000, y: -7000 } } });
    (pass.material.uniforms['shift']!.value as { isVector2?: boolean }).isVector2 = true; await pass.strips(r, this.target, 16); pass.dispose();
    // measure the finished sky: 32 x 16 samples are enough for the soft light
    const small = new WebGLRenderTarget(32, 16, { type: HalfFloatType, minFilter: NearestFilter, magFilter: NearestFilter, depthBuffer: false });
    const copy = new ScreenPass(`varying vec2 vUv; ${SKY_AT} void main() { vec3 c = vec3(0.); for (int i=0;i<4;i++) for (int j=0;j<4;j++) { vec2 q = vUv+(vec2(float(i),float(j))-1.5)/vec2(128.,64.); float e = q.y*1.5707963, a = (q.x-.5)*6.2831853; c += skyAt(vec3(cos(e)*cos(a),sin(e),cos(e)*sin(a))); } gl_FragColor = vec4(c/16.,1.); }`, { uSky: this.uniform });
    copy.render(r, small); const px = new Uint16Array(32 * 16 * 4); r.readRenderTargetPixels(small, 0, 0, 32, 16, px); copy.dispose(); small.dispose();
    const upC = [0, 0, 0], side = [0, 0, 0], low = [0, 0, 0]; let wu = 0, ws = 0, wl = 0;
    for (let y = 0; y < 16; y++) { const e = (y + .5) / 16 * Math.PI / 2, solid = Math.cos(e); for (let x = 0; x < 32; x++) for (let c = 0; c < 3; c++) { const v = DataUtils.fromHalfFloat(px[(y * 32 + x) * 4 + c]!); upC[c]! += v * solid * Math.sin(e); side[c]! += v * solid * Math.cos(e); if (y < 2) low[c]! += v; } wu += 32 * solid * Math.sin(e); ws += 32 * solid * Math.cos(e); if (y < 2) wl += 32; }
    const sunC = through.map(t => t * S / Math.PI * mood.sun), soil = map === 'deosai' ? [.13, .135, .07] : [.40, .34, .26], sum = (c: number) => sunC[c]! * up + upC[c]! / wu;
    U.uSun.value.copy(this.direction); U.uSunColor.value.setRGB(sunC[0]!, sunC[1]!, sunC[2]!); const set = (c: Color, f: (i: number) => number) => c.setRGB(f(0), f(1), f(2));
    set(U.uSkyUp.value, c => upC[c]! / wu); set(U.uSkyDown.value, c => soil[c]! * sum(c) * .8); set(U.uSkySide.value, c => .5 * side[c]! / ws + .5 * soil[c]! * sum(c) * .8);
    set(U.uHazeColor.value, c => low[c]! / wl * .86); set(U.uHazeSun.value, c => sunC[c]! * .30);
    U.uHaze.value.set(2.1e-5 * mood.haze * (map === 'deosai' ? .8 : 1), 1 / (weather === 'clear' ? 1100 : 2600), weather === 'clear' ? 1 : .15, 0);
    const mid = .2126 * sum(0) + .7152 * sum(1) + .0722 * sum(2); U.uExposure.value = (weather === 'snow' ? 1.42 : 1.14) / Math.pow(mid, .86); (this.mesh.material as ShaderMaterial).uniforms['uDisc']!.value = weather === 'clear' ? 1 : 0; U.uWet.value = weather === 'rain' ? 1 : 0; U.uSnow.value = weather === 'snow' ? 1 : 0;
    const s = new Scene(); const dome = new ShaderMaterial({ uniforms: { uSky: this.uniform, ground: { value: U.uSkyDown.value } }, side: 2, depthWrite: false, vertexShader: 'varying vec3 vDir; void main() { vDir = position; gl_Position = projectionMatrix*modelViewMatrix*vec4(position,1.); }', fragmentShader: `${SKY_AT} uniform vec3 ground; varying vec3 vDir; void main() { vec3 d = normalize(vDir); gl_FragColor = vec4(mix(ground, skyAt(d), smoothstep(-.05,.02,d.y)),1.); }` });
    const ball = new Mesh(new SphereGeometry(10, 32, 24), dome); s.add(ball); const gen = new PMREMGenerator(r), old = this.environment; this.environment = gen.fromScene(s, 0, .1, 50).texture; gen.dispose(); dome.dispose(); ball.geometry.dispose(); old?.dispose();
  }
}
/** Share of sunlight left after the air, for a sun at this height. */
function transmit(el: number, altitude: number): number[] {
  const r = GROUND + altitude, b = r * Math.sin(el), l = (-b + Math.sqrt(b * b - r * r + TOP * TOP)) / 40; let a = 0, m = 0;
  for (let i = 0; i < 40; i++) { const t = (i + .5) * l, h = Math.sqrt(r * r + t * t + 2 * b * t) - GROUND; a += Math.exp(-h / 8000) * l; m += Math.exp(-h / 1200) * l; }
  return RAYLEIGH.map(k => Math.exp(-(k * a + MIE * 1.1 * m)));
}
