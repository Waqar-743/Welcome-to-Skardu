import { BufferAttribute, BufferGeometry, Mesh, ShaderMaterial, type Texture } from 'three';
import type { Ground } from '../map/ground.ts';
import { COMMON, shared } from '../gfx/shared.ts';
import { type Baked, HEIGHTS } from './bake.ts';
import { SKY_AT } from './sky.ts';
/** Rivers, the lake and the fords. Mountains are mirrored by walking the height map along the reflected ray: no second picture of the scene is needed. */
export function water(g: Ground, baked: Baked, noise: Texture, satellite: Texture, sky: { value: Texture | null }): Mesh {
  const pos = Array.from(g.water.position), idx = Array.from(g.water.index), t = g.track, lake = g.id === 'deosai';
  for (const f of t.file.fords) { const p = t.at((f.s0 + f.s1) / 2), l = (f.s1 - f.s0) * .8, o = pos.length / 3; for (const [a, b] of [[-l, -38], [l, -38], [l, 38], [-l, 38]] as const) pos.push(p.x + p.dx * a - p.dz * b, f.level!, p.z + p.dz * a + p.dx * b); idx.push(o, o + 1, o + 2, o, o + 2, o + 3); }
  const geo = new BufferGeometry(); geo.setAttribute('position', new BufferAttribute(new Float32Array(pos), 3)); geo.setIndex(idx);
  const m = new ShaderMaterial({ transparent: true, depthWrite: false, side: 2, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -2,
    uniforms: { ...shared(), uNear: { value: baked.near }, uFar: { value: baked.far }, uNoise: { value: noise }, uSatellite: { value: satellite }, uFarShade: { value: baked.farShade.texture }, uSky: sky },
    vertexShader: 'varying vec3 vRay; varying vec3 vPos; void main() { vPos = position; vRay = position-cameraPosition; gl_Position = projectionMatrix*viewMatrix*vec4(position,1.); }',
    fragmentShader: `${HEIGHTS}${COMMON}${SKY_AT} uniform sampler2D uNoise; uniform sampler2D uSatellite; uniform sampler2D uFarShade; varying vec3 vRay; varying vec3 vPos;
void main() {
  vec2 p = vPos.xz; float dist = length(vRay); vec3 V = -vRay/dist; float bed = groundY(p), depth = max(vPos.y-bed,0.); float flat_ = 1.-smoothstep(900.,4000.,dist);
  vec2 flow = ${lake ? 'vec2(.35,.2)' : 'vec2(-.9,.35)'}; float speed = ${lake ? '.5' : '1.5'}*min(1.,.35+depth);
  vec2 a = texture(uNoise,p/13.-flow*uTime*speed*.05).rg-.5, b = texture(uNoise,p.yx/5.1+flow.yx*uTime*speed*.09).gr-.5, c = texture(uNoise,p/61.+flow*uTime*.006).rg-.5;
  vec2 s = (a*.55+b*.30*(1.-smoothstep(25.,120.,dist))+c*.5)*${lake ? '.30' : '.42'}*flat_; s *= mix(.25,1.,smoothstep(.0,.5,depth))*mix(.35,1.,smoothstep(.0,.25,V.y));
  vec3 n = normalize(vec3(s.x,1.,s.y)); float f = .02+.98*pow(1.-max(dot(n,V),.0),5.); f = min(f,.92);
  vec3 R = reflect(-V,n); R.y = max(R.y,.015); R = normalize(R); vec3 ref = skyAt(R); float glow = pow(max(dot(R,uSun),0.),350.)*9.+pow(max(dot(R,uSun),0.),40.)*.25;
  // mirror of the land
  vec3 C = reflect(-V,normalize(vec3(s.x*.22,1.,s.y*.22))); C = normalize(vec3(C.x,max(C.y,.012),C.z)); float t = 24., hit = 0.; vec3 q = vPos, qq = vPos; for (int i=0;i<18;i++) { q = vPos+C*t; float k = 1.-smoothstep(0.,.035*t+1.,q.y-farY(q.xz)); if (k > hit) { hit = k; qq = q; } if (k > .99 || q.y > 3200.) break; t *= 1.36; }
  if (hit > .01) { q = qq; vec3 l = textureLod(uSatellite,(q.xz+8192.)/16384.,2.).rgb*.85; vec4 sh = textureLod(uFarShade,(q.xz+8192.)/16392.,1.); vec2 m = sh.rg*2.-1.; vec3 nn = vec3(m.x,sqrt(max(.01,1.-dot(m,m))),m.y); l = mix(l,vec3(.78),max(uSnow,smoothstep(1900.,2500.,q.y))); l *= uSunColor*max(dot(nn,uSun),0.)*sh.a+skyLight(nn)*.9; ref = mix(ref,haze(l,q-vPos,vPos.y),hit); glow *= 1.-hit; }
  vec4 here = texture(uFarShade,(p+8192.)/16392.);
  vec3 deep = ${lake ? 'vec3(.012,.060,.085)' : 'vec3(.115,.150,.135)'}, shallow = ${lake ? 'vec3(.07,.17,.17)' : 'vec3(.23,.235,.19)'}; vec3 body = mix(shallow,deep,1.-exp(-depth*${lake ? '.55' : '1.1'}))*(uSunColor*uSun.y*here.a+uSkyUp);
  float clear_ = 1.-exp(-depth*${lake ? '2.4' : '3.4'}); vec3 col = mix(body,ref,f)+uSunColor*glow*f*here.a*(1.-uWet);
  float lap = .5+.5*sin(uTime*1.3+a.x*9.+depth*26.); float foam = (1.-smoothstep(.02,${lake ? '.16' : '.26'},depth))*smoothstep(.45,.75,texture(uNoise,p/2.3+flow*uTime*.03).g+.2*lap)*.5*flat_;
  ${lake ? '' : 'foam = max(foam, smoothstep(.70,.9,texture(uNoise,vec2(dot(p,vec2(.93,-.36))/34.+uTime*.05,dot(p,vec2(.36,.93))/7.)).a*.7+a.x*.9)*.35*smoothstep(1400.,200.,dist));'}
  col = mix(col,vec3(.75)*(uSunColor*uSun.y*here.a+uSkyUp),foam);
  if (uWet > .5) { for (int k=0;k<2;k++) { vec2 e = p*(2.3+float(k)*1.1)+float(k)*7.3, cell = floor(e); vec3 z = fract(sin(vec3(dot(cell,vec2(12.99,78.2)),dot(cell,vec2(39.3,11.1)),dot(cell,vec2(73.1,52.2))))*437.5); float h = fract(z.x+uTime*1.1), r = length(fract(e)-.3-.4*z.yz); col += uSkyUp*.55*band_((r-h*.28)*1.4)*(1.-h)*(1.-h)*(1.-smoothstep(8.,32.,dist)); } }
  float alpha = max(max(clear_,f*smoothstep(0.,.05,depth)),foam)*smoothstep(0.,.03,depth+.012);
  gl_FragColor = vec4(grade(haze(col,vRay,cameraPosition.y)),alpha);
}`.replace('void main()', 'float band_(float d) { return 1.-smoothstep(.02,.05,abs(d)); }\nvoid main()') });
  const mesh = new Mesh(geo, m); mesh.frustumCulled = false; mesh.renderOrder = 45; return mesh;
}
