import { BufferAttribute, BufferGeometry, Mesh, ShaderMaterial, type Texture, Object3D } from 'three';
import type { Ground } from '../map/ground.ts';
import { COMMON, shared } from '../gfx/shared.ts';
/** The real peaks beyond the 16 km map, out to 30 km, in twelve wedges so those behind the eye are skipped. */
export function horizon(g: Ground, noise: Texture, relief: Texture, color: Texture): Object3D {
  const root = new Object3D(), deosai = g.id === 'deosai';
  const material = new ShaderMaterial({ uniforms: { ...shared(), uNoise: { value: noise }, uRelief: { value: relief }, uColor: { value: color } }, side: 2,
    vertexShader: 'attribute vec3 tint; varying vec3 vN; varying vec3 vC; varying vec3 vRay; varying vec3 vPos; void main() { vN = normal; vC = tint; vPos = position; vRay = position-cameraPosition; gl_Position = projectionMatrix*viewMatrix*vec4(position,1.); }',
    fragmentShader: `precision highp sampler2DArray; ${COMMON} uniform sampler2D uNoise; uniform sampler2DArray uRelief; uniform sampler2DArray uColor; varying vec3 vN; varying vec3 vC; varying vec3 vRay; varying vec3 vPos;
void main() { vec3 N = normalize(vN); if (N.y < 0.) N = -N; float steep = 1.-N.y; vec3 w = abs(N); bool x = w.x > w.z; vec2 f = x ? vec2(vPos.z,-vPos.y) : vec2(vPos.x,-vPos.y);
  vec4 big = texture(uNoise,vPos.xz/9000.), rib = texture(uNoise,vec2(f.x/1400.+big.r*.2,f.y/6200.)), fine = texture(uNoise,f/vec2(700.,1100.)+big.rg*.1); vec2 r = texture(uRelief,vec3(f/620.,3.)).ra*2.-1.; vec3 cc = texture(uColor,vec3(f/620.,3.)).rgb*2.;
  vec3 side = x ? vec3(0.,0.,1.) : vec3(1.,0.,0.); vec3 n = normalize(N+(side*((rib.a-.5)*1.5+(fine.a-.5)*.6+r.x*.6)+vec3(0.,(fine.g-.5)*.5+r.y*.4,0.))*smoothstep(.02,.2,steep));
  vec3 alb = vC*vC*.9; float l = dot(alb,vec3(.33)); alb = mix(vec3(l),alb,.7); alb = mix(vec3(.19,.17,.15),alb,.6)*(.6+.55*rib.a)*(.8+.4*fine.r)*mix(vec3(1.),cc,.6);
  float line = smoothstep(${deosai ? '420.,900.' : '1500.,2300.'},vPos.y+${deosai ? '350' : '700'}.*(big.r-.5)+${deosai ? '200' : '420'}.*(fine.r-.5)-${deosai ? '400' : '900'}.*steep); float snow = max(line*smoothstep(.15,.5,n.y-.25*steep+(rib.r-.5)*.5), uSnow*smoothstep(.4,.7,n.y)); alb = mix(alb,vec3(.8,.82,.86),snow);
  vec3 c = alb*(uSunColor*max(dot(n,uSun),0.)*smoothstep(-.05,.15,dot(N,uSun))+skyLight(n)*.85); gl_FragColor = vec4(grade(haze(c,vRay,cameraPosition.y)),1.); }` });
  for (const s of g.horizon) { const b = new BufferGeometry(); b.setAttribute('position', new BufferAttribute(s.position, 3)); b.setAttribute('tint', new BufferAttribute(s.color!, 3, true)); b.setIndex(new BufferAttribute(s.index, 1)); b.computeVertexNormals(); const m = new Mesh(b, material); m.renderOrder = 40; root.add(m); }
  return root;
}
