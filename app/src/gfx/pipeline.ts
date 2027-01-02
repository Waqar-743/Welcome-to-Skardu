import { type Camera, LinearFilter, NearestFilter, type Scene, SRGBColorSpace, UnsignedByteType, Vector2, type WebGLRenderer, WebGLRenderTarget } from 'three';
import type { Quality } from '../core/types.ts';
import { ScreenPass } from './screen.ts';
const SAMPLES: Record<Quality, number> = { low: 0, medium: 4, high: 4 }, WEAK: Record<Quality, number> = { low: 0, medium: 2, high: 4 };
/** Chips inside laptop processors: fewer edge samples and cheaper texture reads on Medium. */
export const weakChip = (r: WebGLRenderer): boolean => { const g = r.getContext(), e = g.getExtension('WEBGL_debug_renderer_info'); return /intel(?!.*\barc\b)|mali|adreno|powervr|swiftshader|llvmpipe|radeon\(tm\) graphics|vega \d\b/i.test(String(g.getParameter(e ? e.UNMASKED_RENDERER_WEBGL : g.RENDERER))); };
const LIMIT: Record<Quality, [number, number]> = { low: [.5, .75], medium: [.6, 1], high: [.75, 1.25] };
/** Scene -> display-light target with edge smoothing -> one last pass: sharpening, glow, speed blur, vignette. Render size follows the measured frame time. */
export class Pipeline {
  private readonly r: WebGLRenderer; private target: WebGLRenderTarget; private readonly glowA: WebGLRenderTarget; private readonly glowB: WebGLRenderTarget;
  private readonly final: ScreenPass; private readonly bright: ScreenPass; private readonly blur: ScreenPass; private quality: Quality = 'medium'; private readonly size = new Vector2();
  scale = 1; speed = 0; damage = 0; private slow = 0; private fast = 0; private last = 0; readonly fixed: boolean; readonly weak: boolean;
  constructor(r: WebGLRenderer, fixedScale?: number) {
    this.r = r; this.weak = weakChip(r); this.fixed = fixedScale !== undefined; if (fixedScale) this.scale = fixedScale; const small = () => new WebGLRenderTarget(4, 4, { type: UnsignedByteType, depthBuffer: false, minFilter: LinearFilter, magFilter: LinearFilter, colorSpace: SRGBColorSpace });
    this.target = this.make(4, 4); this.glowA = small(); this.glowB = small();
    this.bright = new ScreenPass('uniform sampler2D t; uniform vec2 px; varying vec2 vUv; void main() { vec3 c = vec3(0.); for (int i=0;i<4;i++) { vec2 o = (vec2(float(i&1),float(i>>1))-.5)*px*2.; vec3 s = min(texture(t,vUv+o).rgb,1.); float l = max(s.r,max(s.g,s.b)); c += s*smoothstep(.62,1.,l); } gl_FragColor = vec4(c*.25,1.); }', { t: { value: null }, px: { value: new Vector2() } });
    this.blur = new ScreenPass('uniform sampler2D t; uniform vec2 d; varying vec2 vUv; void main() { vec3 c = texture(t,vUv).rgb*.196; c += (texture(t,vUv+d*1.41).rgb+texture(t,vUv-d*1.41).rgb)*.297; c += (texture(t,vUv+d*3.29).rgb+texture(t,vUv-d*3.29).rgb)*.094; c += (texture(t,vUv+d*5.2).rgb+texture(t,vUv-d*5.2).rgb)*.011; gl_FragColor = vec4(c,1.); }', { t: { value: null }, d: { value: new Vector2() } });
    this.final = new ScreenPass(`uniform sampler2D t; uniform sampler2D glow; uniform vec2 px; uniform float speed; uniform float hurt; uniform float sharp; varying vec2 vUv;
void main() {
  vec2 c0 = vUv-vec2(.5,.52); vec3 c = texture(t,vUv).rgb;
#if SMOOTH
  // no edge samples on this setting: find the edge direction from brightness and blend along it
  { const vec3 L = vec3(.299,.587,.114); float m = sqrt(dot(c,L)), nw = sqrt(dot(texture(t,vUv+px*vec2(-.5,.5)).rgb,L)), ne = sqrt(dot(texture(t,vUv+px*.5).rgb,L)), sw = sqrt(dot(texture(t,vUv-px*.5).rgb,L)), se = sqrt(dot(texture(t,vUv+px*vec2(.5,-.5)).rgb,L)); float lo = min(m,min(min(nw,ne),min(sw,se))), hi = max(m,max(max(nw,ne),max(sw,se)));
    if (hi-lo > max(.035,hi*.11)) { vec2 d = vec2((nw+ne)-(sw+se),(nw+sw)-(ne+se)); d = clamp(d/(min(abs(d.x),abs(d.y))+max((nw+ne+sw+se)*.03,.008)),-6.,6.)*px; vec3 a = .5*(texture(t,vUv+d*(-.1667)).rgb+texture(t,vUv+d*.1667).rgb), b = a*.5+.25*(texture(t,vUv-d*.5).rgb+texture(t,vUv+d*.5).rgb); float l = sqrt(dot(b,L)); c = l < lo || l > hi ? a : b; } }
#endif
#if SHARP
  vec3 a = texture(t,vUv+vec2(px.x,0.)).rgb, b = texture(t,vUv-vec2(px.x,0.)).rgb, d = texture(t,vUv+vec2(0.,px.y)).rgb, e = texture(t,vUv-vec2(0.,px.y)).rgb; vec3 lo = min(c,min(min(a,b),min(d,e))), hi = max(c,max(max(a,b),max(d,e)));
  vec3 w = sqrt(clamp(min(lo,1.-hi)/max(hi,1e-4),0.,1.))*-.155*sharp; c = clamp((c+(a+b+d+e)*w)/(1.+4.*w),0.,1.);
#endif
  float edge = dot(c0,c0); float k = speed*smoothstep(.05,.42,edge);
  if (k > .004) { vec2 st = c0*k*.034; float j = fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584))))-.5; c = (c + texture(t,vUv-st*(1.+j)).rgb+texture(t,vUv-st*(2.+j)).rgb+texture(t,vUv-st*(3.+j)).rgb+texture(t,vUv-st*(4.+j)).rgb)*.2; }
  c += texture(glow,vUv).rgb*.34*(1.-c*.6); c *= 1.-.26*edge; c = mix(c, c*vec3(1.1,.45,.38), hurt*smoothstep(.08,.5,edge));
  c = mix(c*12.92, 1.055*pow(max(c,0.),vec3(.41666))-.055, step(.0031308,c)); gl_FragColor = vec4(c+(fract(52.98*fract(dot(gl_FragCoord.xy,vec2(.0671,.00584))))-.5)/255.,1.);
}`, { t: { value: null }, glow: { value: this.glowA.texture }, px: { value: new Vector2() }, speed: { value: 0 }, hurt: { value: 0 }, sharp: { value: 1 } }, { SHARP: 1, SMOOTH: 0 });
  }
  private make(w: number, h: number): WebGLRenderTarget { return new WebGLRenderTarget(w, h, { type: UnsignedByteType, colorSpace: SRGBColorSpace, samples: (this.weak ? WEAK : SAMPLES)[this.quality], minFilter: LinearFilter, magFilter: LinearFilter, generateMipmaps: false }); }
  setQuality(q: Quality): void { this.quality = q; const fm = this.final.material, none = (this.weak ? WEAK : SAMPLES)[q] === 0 ? 1 : 0; if (fm.defines['SMOOTH'] !== none) { fm.defines['SMOOTH'] = none; fm.needsUpdate = true; } this.target.dispose(); this.target = this.make(4, 4); if (!this.fixed) this.scale = Math.min(Math.max(this.scale, LIMIT[q][0]), LIMIT[q][1]); this.resize(); }
  resize(): void {
    this.r.getSize(this.size); const w = Math.max(2, Math.round(this.size.x * this.scale)), h = Math.max(2, Math.round(this.size.y * this.scale)); this.target.setSize(w, h);
    const a = Math.max(2, w >> 2), b = Math.max(2, h >> 2); this.glowA.setSize(a, b); this.glowB.setSize(a, b);
  }
  render(scene: Scene, camera: Camera): void {
    const r = this.r; r.setRenderTarget(this.target); r.render(scene, camera); r.setRenderTarget(null);
    const u = this.bright.material.uniforms, w = this.target.width, h = this.target.height; u['t']!.value = this.target.texture; (u['px']!.value as Vector2).set(1 / w, 1 / h); this.bright.render(r, this.glowA);
    const b = this.blur.material.uniforms, d = b['d']!.value as Vector2; for (let i = 0; i < 2; i++) { const s = 1 + i * 1.8; b['t']!.value = this.glowA.texture; d.set(s / this.glowA.width, 0); this.blur.render(r, this.glowB); b['t']!.value = this.glowB.texture; d.set(0, s / this.glowA.height); this.blur.render(r, this.glowA); }
    const f = this.final.material.uniforms; f['t']!.value = this.target.texture; (f['px']!.value as Vector2).set(1 / w, 1 / h); f['speed']!.value = this.speed; f['hurt']!.value = this.damage; this.final.render(r, null);
  }
  /** Called with the real time between frames: lowers the render size when the chip is late, raises it slowly when there is room. */
  pace(ms: number, now: number): void {
    if (this.fixed || ms > 250) return; if (ms > 19.5) { this.slow += ms > 30 ? 2 : 1; this.fast = 0; } else { this.fast++; this.slow = Math.max(0, this.slow - .5); }
    const [lo, hi] = LIMIT[this.quality]; let s = this.scale; if (this.slow > 24) s = Math.max(lo, s * .9); else if (this.fast > 480) s = Math.min(hi, s * 1.06); else return;
    this.slow = this.fast = 0; if (s !== this.scale && now - this.last > 1500) { this.last = now; this.scale = s; this.resize(); }
  }
  get pixels(): [number, number] { return [this.target.width, this.target.height]; }
}
export { NearestFilter };
