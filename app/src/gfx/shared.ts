import { Color, DataTexture, type Material, type Object3D, type Mesh, RGBAFormat, ShaderChunk, type Texture, Vector3, Vector4, type IUniform } from 'three';

const blank = new DataTexture(new Uint8Array([128, 128, 255, 255]), 1, 1, RGBAFormat); blank.needsUpdate = true;
/** One set of uniforms for the whole scene. Values change here and every material follows.
 *  Colours are radiance: light / pi, so `albedo * (uSunColor * ndl + skyLight(n))` is the finished colour before haze. */
export const U = {
  uTime: { value: 0 },
  uSun: { value: new Vector3(0, 1, 0) },
  uSunColor: { value: new Color(3, 2.6, 2) },
  uSkyUp: { value: new Color(.4, .5, .7) },       // light from above
  uSkySide: { value: new Color(.5, .5, .5) },     // light from the horizon
  uSkyDown: { value: new Color(.25, .2, .15) },   // light thrown back by the ground
  uHaze: { value: new Vector4(2.2e-5, 1 / 900, .5, 0) },  // density per metre, falloff per metre of height, sun glow, ground mist
  uHazeColor: { value: new Color(.5, .6, .75) },
  uHazeSun: { value: new Color(1, .75, .5) },
  uExposure: { value: 1 },
  uSaturation: { value: 1.15 },
  uWet: { value: 0 }, uSnow: { value: 0 },
  uShade: { value: blank as Texture },            // race area: normal x, normal z, open sky, sun
  uShadeRect: { value: new Vector4(0, 0, 1, 0) }, // origin x z, 1 / size, on/off
} satisfies Record<string, IUniform>;
export type SharedUniforms = typeof U;

export const COMMON = /* glsl */`
uniform float uTime; uniform vec3 uSun; uniform vec3 uSunColor; uniform vec3 uSkyUp; uniform vec3 uSkySide; uniform vec3 uSkyDown;
uniform vec4 uHaze; uniform vec3 uHazeColor; uniform vec3 uHazeSun; uniform float uExposure; uniform float uSaturation; uniform float uWet; uniform float uSnow;
/** Soft light of the whole sky and the ground on a surface facing n. */
vec3 skyLight(vec3 n) { float u = n.y; return u > 0. ? mix(uSkySide, uSkyUp, u*(.6+.4*u)) : mix(uSkySide, uSkyDown, -u); }
/** Air between the eye and a point. ray = point - eye in world axes, eye = height of the camera. */
vec3 haze(vec3 c, vec3 ray, float eye) {
  float d = length(ray); vec3 dir = ray/max(d,1e-3);
  float k = uHaze.y, dy = dir.y*d*k; float f = uHaze.x*d*exp(-max(eye,0.)*k)*(abs(dy) > 1e-3 ? (1.-exp(-clamp(dy,-20.,20.)))/dy : 1.);
  f = min(f, 14.);
  vec3 through = exp(-f*mix(vec3(1.),vec3(.72,.95,1.28),min(uHaze.z,1.)));
  float mu = max(dot(dir,uSun),0.); float m2 = mu*mu; float m8 = m2*m2*m2*m2;
  vec3 air = uHazeColor + uHazeSun*uHaze.z*(.35*m2*mu + .9*m8*m2);
  return c*through + air*(1.-through);
}
/** Film curve (AgX, after Troy Sobotka and Benjamin Wrensch) with a little more punch. Returns display light, still linear. */
vec3 grade(vec3 c) {
  c *= uExposure;
  c = mat3(.842479062253094,.0423282422610123,.0423756549057051,.0784335999999992,.878468636469772,.0784336,.0792237451477643,.0791661274605434,.879142973793104)*max(c,0.);
  c = clamp((log2(max(c,1e-8))+12.47393)/16.5,0.,1.);
  vec3 x2 = c*c, x4 = x2*x2;
  c = 15.5*x4*x2 - 40.14*x4*c + 31.96*x4 - 6.868*x2*c + .4298*x2 + .1191*c - .00232;
  float l = dot(c,vec3(.2126,.7152,.0722)); c = pow(max(c,0.),vec3(1.27)); c = l + uSaturation*1.16*(c-l);
  c = mat3(1.19687900512017,-.0528968517574562,-.0529716355144438,-.0980208811401368,1.15190312990417,-.0980434501171241,-.0990297440797205,-.0989611768448433,1.15107367264116)*c;
  return clamp(pow(max(c,0.),vec3(2.2)),0.,1.);
}
`;
/** For own ShaderMaterials: vertex needs `vRay = worldPosition - cameraPosition`; finish the fragment with
 *  `gl_FragColor = vec4(grade(haze(colour, vRay, cameraPosition.y)), alpha);` and spread `...U` into the uniforms. */
export const shared = (): SharedUniforms => ({ ...U });

/** The picture is written as display light into an sRGB target, so three's own last steps are replaced. Call once, after the first PMREM was made. */
export function install(): void {
  const c = ShaderChunk as Record<string, string>;
  c.fog_pars_vertex = '#ifdef USE_FOG\nvarying vec3 vRay; varying vec2 vShade; uniform sampler2D uShade; uniform vec4 uShadeRect;\n#endif';
  c.fog_vertex = `#ifdef USE_FOG
  vRay = mvPosition.xyz*mat3(viewMatrix);
  { vec2 q = (vRay.xz+cameraPosition.xz-uShadeRect.xy)*uShadeRect.z; vec4 s = textureLod(uShade,q,0.); float i = step(0.,min(q.x,q.y))*step(max(q.x,q.y),1.)*uShadeRect.w; vShade = mix(vec2(1.),s.ba,i); }
#endif`;
  c.fog_pars_fragment = `#ifdef USE_FOG\nvarying vec3 vRay; varying vec2 vShade;\n${COMMON}\n#endif`;
  c.fog_fragment = '#ifdef USE_FOG\ngl_FragColor.rgb = haze(gl_FragColor.rgb, vRay, cameraPosition.y);\n#endif';
  c.tonemapping_fragment = '#ifdef USE_FOG\ngl_FragColor.rgb = grade(gl_FragColor.rgb);\n#else\n#if defined( TONE_MAPPING )\ngl_FragColor.rgb = toneMapping( gl_FragColor.rgb );\n#endif\n#endif';
  // baked terrain shadow on the sun, one analytic sky light instead of costly irradiance lookups
  c.lights_fragment_begin = c.lights_fragment_begin!.replace('getDirectionalLightInfo( directionalLight, directLight );', 'getDirectionalLightInfo( directionalLight, directLight );\n#ifdef USE_FOG\ndirectLight.color *= vShade.y;\n#endif')
    .replace(/vec3 irradiance = getAmbientLightIrradiance\( ambientLightColor \);/, 'vec3 irradiance = getAmbientLightIrradiance( ambientLightColor );\n#ifdef USE_FOG\n{ vec3 wn = inverseTransformDirection(normal, viewMatrix); irradiance += PI*skyLight(wn)*mix(.35,1.,vShade.x); }\n#endif');
  c.lights_fragment_maps = c.lights_fragment_maps!.replace('irradiance += getIBLIrradiance( geometryNormal );', '');
  // rain darkens and polishes, snow lies on what faces the sky
  const weather = `
#ifdef USE_FOG
{ vec3 wn = inverseTransformDirection(normal, viewMatrix); float lie = uSnow*smoothstep(.45,.85,wn.y); diffuseColor.rgb = mix(diffuseColor.rgb*(1.-.3*uWet), vec3(.78,.8,.84), lie); }
#endif
`;
  c.lights_lambert_fragment = weather + c.lights_lambert_fragment!; c.lights_physical_fragment = weather + c.lights_physical_fragment! + '\n#ifdef USE_FOG\nmaterial.roughness = mix(material.roughness, max(.08,material.roughness*.45), uWet);\n#endif\n';
}
const done = new WeakSet<Material>();
/** Connects standard materials to the shared uniforms. Keeps an existing onBeforeCompile. */
export function adoptMaterial(m: Material): void {
  if (done.has(m) || (m as { isShaderMaterial?: boolean }).isShaderMaterial) return; done.add(m);
  const own = m.onBeforeCompile; const key = m.customProgramCacheKey.bind(m);
  m.onBeforeCompile = (shader, renderer) => { Object.assign(shader.uniforms, U); own.call(m, shader, renderer); }; m.customProgramCacheKey = () => 'r3' + key() + own.toString().length; (m as { fog?: boolean }).fog = true; m.needsUpdate = true;
}
export function adoptTree(o: Object3D, cast: boolean): void {
  o.traverse(c => { const m = c as Mesh; if (!m.material) return; for (const x of Array.isArray(m.material) ? m.material : [m.material]) adoptMaterial(x); if (cast) m.castShadow = true; m.receiveShadow = true; });
}
