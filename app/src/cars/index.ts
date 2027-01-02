import { CanvasTexture, Color, DoubleSide, DynamicDrawUsage, Euler, Group, InstancedMesh, Matrix4, Mesh, MeshBasicMaterial, MeshPhysicalMaterial, MeshStandardMaterial, SRGBColorSpace, Vector2, Vector4, type BufferGeometry, type Texture } from 'three'
import { clamp, smooth, type CameraMode, type CarState } from '../core/types.ts'
import type { Context } from '../core/context.ts'
import { CARS } from '../sim/specs.ts'
import { weakChip } from '../gfx/pipeline.ts'
export { CarCamera } from './camera.ts'

const root = 'models/cars/'
const colours = [0xb95122,0x24b6c1,0xf0cd42,0xca3741,0xc5d6b8,0x4486e4]
const near = 30, far = 74 // change mesh when smaller than about 120 / 40 pixels

function numbers(car: CarState) {
  const canvas = document.createElement('canvas')
  canvas.width = 512; canvas.height = 1024
  const g = canvas.getContext('2d')!
  g.fillStyle = '#142334'; g.fillRect(0,0,512,512)
  g.fillStyle = '#fff9df'; g.fillRect(8,8,496,373)
  g.fillStyle = '#c7471e'; g.fillRect(8,8,496,66)
  g.fillStyle = '#fff9df'; g.textAlign = 'center'
  g.font = 'bold 44px sans-serif'; g.fillText('SARFARANGA',256,57)
  g.font = '900 65px sans-serif'; g.fillText(car.player ? 'WAQAR AHMED' : 'RALLY  '+car.number,256,472,490)
  g.fillStyle = '#121c27'; g.font = 'italic 1000 338px sans-serif'; g.fillText(String(car.number),245,345,456)
  g.translate(256,768)
  g.fillStyle='#10181c';g.fillRect(-256,-256,512,512)
  g.font='bold 34px sans-serif'
  for(let i=0;i<=10;i++){
    const a=-2.35+i*.47
    g.fillStyle=i>=9?'#ff7042':'#ffebbb'
    g.fillText(String(i*20),Math.sin(a)*151,11-Math.cos(a)*151)
  }
  g.fillStyle='#edc993';g.font='bold 26px sans-serif';g.fillText('KM/H',0,103)
  const tex = new CanvasTexture(canvas)
  tex.colorSpace = SRGBColorSpace; tex.flipY = false; tex.anisotropy = 4
  return tex
}

const vary = `
varying vec3 carP;
varying vec2 tileUV;
flat varying float tile;
uniform vec4 dent, drive, lamps, dims; uniform float aboard, lean, gone;
`
const motion = `
mat2 turnCar(float a){return mat2(cos(a),sin(a),-sin(a),cos(a));}
`
const transform = `
carP=position;
tileUV=fract(uv*8.);
tile=uv.y>=.5 ? 32. : floor(uv.x*8.)+8.*floor(uv.y*8.);
float sy=dims.y;
if(tile==32.){
  vec3 pivot=vec3(.39,1.445*sy,.268);
  float w=smoothstep(1.416*sy,1.49*sy,position.y);
  vec3 p=position-pivot;
  p.xz=turnCar(drive.x*.32*w)*p.xz;
  p.xy=turnCar(lean*w)*p.xy;
  transformed=aboard>.5 ? vec3(0.,.74,0.) : p+pivot;
}
if(tile==16.){
  vec2 pivot=vec2(position.x<.39?.286:.486,1.16*sy);
  transformed.xy=pivot+turnCar(2.35-4.7*(position.x<.39?drive.y:drive.z))*(position.xy-pivot);
}
if(tile>=17. && tile<=19.){
  vec2 pivot=vec2(.39,1.15*sy);
  transformed.xy=pivot+turnCar(-drive.x*.81*(1.-smoothstep(-.12,.2,position.z)))*(position.xy-pivot);
}
#ifndef USE_INSTANCING
vec2 damageEnd=smoothstep(vec2(dims.x*.56),vec2(dims.x),vec2(-position.z,position.z))*dent.xy;
vec2 damageSide=smoothstep(vec2(.43),vec2(dims.z),vec2(-position.x,position.x))*dent.zw;
float folds=.71+.24*sin(position.y*27.+position.x*14.+position.z*9.);
transformed.z+=(damageEnd.x-damageEnd.y)*folds*.33;
transformed.x+=(damageSide.x-damageSide.y)*folds*.19;
if(tile==14.) transformed.y+=damageEnd.x*(.145+.05*sin(drive.w*32.));
#endif
`
const finish = `
if(gone>0. && fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))<gone) discard;
vec2 patchUV=clamp((tileUV-.025)/.95,0.,1.);
vec3 base=texture2D(trimMap,carUV).rgb;
vec3 packCar=texture2D(ormMap,carUV).rgb;
float grimeCar=0.;
if(tile==32.) {
  vec2 suit=vec2(carUV.x,(carUV.y-.5)*2.);
  base=texture2D(pilotMap,suit).rgb;
  if(playerCar<.5 && suit.y>.702) base=suit.y<.852 ? vec3(.04,.07,.1) : base*vec3(.41,.62,.85);
} else if(tile==12. || tile==13.) {
  base=texture2D(labelMap,vec2(patchUV.x,tile==12.?patchUV.y*.375:.38+patchUV.y*.12)).rgb;
} else {
  if(tile==27.) base*=.91+.09*cos(111.*patchUV.y);
  if(tile==24.){
    vec2 lens=patchUV*2.-1.;
    float r=length(lens);
    float facets=.06*cos(lens.x*57.)+.08*cos(lens.y*39.);
    float silver=.13+.56*pow(abs(lens.y),1.2)+facets+.11*cos(atan(lens.y,lens.x)*18.)+.16*smoothstep(.44,.49,lens.y);
    base=vec3(.83,.93,1.)*mix(.036,max(.05,silver),smoothstep(.17,.24,r));
    packCar.gb=vec2(.18,.58);
  }
  if(tile==22. || tile==8. || tile==23.) base*=.48+.12*cos(carP.y*590.);
  if(tile==15. && abs(carP.x-.486)<.09){
    vec2 d=(carP.xy-vec2(.486,1.16*dims.y))/.177;
    base=texture2D(labelMap,vec2(.5+d.x,.75-.5*d.y)).rgb;
  }
  if(tile==0. || tile==14.){
    vec3 pat=texture2D(stripeMap,clamp(vec2(.5+carP.z/(2.*dims.x),carP.y*.96-.36),0.,1.)).rgb;
    if(tile==14.) pat=mix(vec3(1,0,0),vec3(0,1,0),1.-smoothstep(.085,.092,abs(abs(carP.x)-.204)));
    base*=pat.r*enamel+pat.g*vec3(1.,.88,.63)+pat.b*vec3(.012,.028,.05);
  }
  #ifdef USE_INSTANCING
  vec2 proj=carP.yz+carP.x*.2;
  if(tile==26.) base=mix(base,vec3(.21),lamps.w);
  float low=1.;
  #else
  vec2 proj=vec2(carP.x+carP.z*.82,carP.y+carP.z*.19);
  float low=1.-smoothstep(.45,1.02,carP.y);
  #endif
  float speck=texture2D(grimeMap,proj*.74).r;
  grimeCar=min(.58,lamps.z*low*smoothstep(.08,.86,speck));
  float scrape=max(max(dent.x,dent.y),max(dent.z,dent.w))*smoothstep(.72,.91,speck);
  base=mix(mix(base,vec3(.37,.256,.15),grimeCar),vec3(.65,.61,.53),scrape);
}
diffuseColor.rgb*=base;
`

function finishMaterial(mat: MeshStandardMaterial, maps: Texture[], car: CarState, label: Texture, glass: boolean) {
  const s = CARS[car.spec]
  const u = {
    trimMap:{value:maps[0]},ormMap:{value:maps[1]},pilotMap:{value:maps[2]},stripeMap:{value:maps[3]},grimeMap:{value:maps[4]},labelMap:{value:label},
    playerCar:{value:Number(car.player)},enamel:{value:new Color(colours[car.player ? 0 : 1+(car.id+4)%5])},
    dims:{value:new Vector4(s.halfLength,s.height/1.86,s.halfWidth,0)},
    lean:{value:0}, gone:{value:0}, aboard:{value:0}, drive:{value:new Vector4()}, lamps:{value:new Vector4()}, dent:{value:new Vector4()}
  }
  mat.customProgramCacheKey = () => glass ? 'rally-window' : 'rally-body'
  mat.onBeforeCompile = shader => {
    Object.assign(shader.uniforms,u)
    shader.vertexShader = vary + motion + 'varying vec2 carUV;\n' + shader.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\ncarUV=uv;\n'+transform)
    shader.fragmentShader = vary + `
      varying vec2 carUV;
      uniform vec3 enamel; uniform float playerCar;
      uniform sampler2D trimMap,ormMap,pilotMap,stripeMap,grimeMap,labelMap;
    ` + shader.fragmentShader
    if (glass) {
      shader.fragmentShader = shader.fragmentShader.replace('#include <color_fragment>',`
        if(gone>0. && fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))<gone) discard;
        vec2 g=tileUV-vec2(.32,.42);
        float r=length(g);
        float a=atan(g.y,g.x);
        float cracks=smoothstep(.993,1.,cos(a*13.+sin(r*56.)*.2+sin(a*6.)*2.));
        float fracture=smoothstep(.25,.88,dent.x+dent.z*.6+dent.w*.6)*(1.-smoothstep(.07,.45,r))*cracks;
        diffuseColor+=vec4(.73,.8,.85,.72)*fracture;`)
      return
    }
    shader.fragmentShader = shader.fragmentShader
      .replace('#include <map_fragment>',finish)
      .replace('#include <roughnessmap_fragment>','float roughnessFactor=mix(packCar.g,.87,grimeCar);')
      .replace('#include <metalnessmap_fragment>','float metalnessFactor=packCar.b*(1.-grimeCar);')
      .replace('#include <emissivemap_fragment>',`
        if(tile==22.) totalEmissiveRadiance+=vec3(1.,.013,.003)*(dims.w*.065+lamps.x*4.);
        if(tile==23.) totalEmissiveRadiance+=vec3(1.9)*lamps.y;
        if(tile==24.) totalEmissiveRadiance+=vec3(1.,.88,.68)*dims.w;
        if(tile==15. || tile==16. || tile==13. || tile==12.) totalEmissiveRadiance+=base*.26;`)
      .replace('#include <lights_physical_fragment>',`#include <lights_physical_fragment>
        #ifdef USE_CLEARCOAT
        if(tile!=0. && tile!=1. && tile!=2. && tile!=14.) material.clearcoat=0.;
        #endif`)
  }
  return u
}

class Vehicle {
  group = new Group()
  body: Mesh<BufferGeometry,MeshStandardMaterial>
  wheels: InstancedMesh<BufferGeometry,MeshStandardMaterial>
  glass: Mesh<BufferGeometry,MeshStandardMaterial>
  label: CanvasTexture
  parts: BufferGeometry[] = []
  uniforms: ReturnType<typeof finishMaterial>[]
  private rotation = new Euler(0,0,0,'YXZ')
  private matrix = new Matrix4()
  private dirt = .19
  private casters: Mesh[] = []
  ghost = false
  private vx = 0
  private vz = 0
  private lean = 0
  private lod = -1
  constructor(ctx:Context, c:CarState, model: Group, maps:Texture[]) {
    for(let i=0;i<3;i++) for(const key of ['body','wheel','glass']) this.parts.push((model.getObjectByName(key+i) as Mesh).geometry)
    const weak = weakChip(ctx.renderer)
    const mat = c.player && !weak ? new MeshPhysicalMaterial({clearcoat:.78,clearcoatRoughness:.145}) : new MeshStandardMaterial()
    mat.vertexColors=true; mat.side=DoubleSide; mat.normalMap=maps[5]; mat.normalScale=new Vector2(.48,.48)
    const win = new MeshStandardMaterial({color:0x7896a1,transparent:true,opacity:.24,metalness:.32,roughness:.14,depthWrite:false,side:DoubleSide})
    win.forceSinglePass=true
    this.label=numbers(c)
    this.uniforms=[finishMaterial(mat,maps,c,this.label,false),finishMaterial(win,maps,c,this.label,true)]
    this.body=new Mesh(this.parts[0],mat)
    this.wheels=new InstancedMesh(this.parts[1],mat,4)
    this.wheels.instanceMatrix.setUsage(DynamicDrawUsage)
    this.wheels.frustumCulled=false
    this.glass=new Mesh(this.parts[2],win)
    this.group.add(this.body,this.wheels,this.glass)
    ctx.adopt(this.group,{cast:c.player})
    this.glass.castShadow=this.body.castShadow=false
    // a simple copy throws the shadow: same outline, a fraction of the triangles
    const ghostly=new MeshBasicMaterial({colorWrite:false,depthWrite:false,fog:false})
    for(const part of [this.parts[c.player?3:6],...(c.player?[]:[this.parts[7]])]){
      const simple=part===this.parts[7]
      const shape=simple ? new InstancedMesh(part,ghostly,4) : new Mesh(part,ghostly)
      if(shape instanceof InstancedMesh){ shape.instanceMatrix=this.wheels.instanceMatrix; shape.frustumCulled=false }
      shape.castShadow=true; this.group.add(shape); this.casters.push(shape)
    }
    ctx.scene.add(this.group)
  }
  update(ctx:Context,c:CarState,dt:number,mode:CameraMode,force:number) {
    const spec=CARS[c.spec]
    this.group.position.set(c.px,c.py,c.pz)
    this.group.quaternion.set(c.qx,c.qy,c.qz,c.qw)
    const dist=ctx.camera.position.distanceTo(this.group.position)
    for(const s of this.casters) s.visible=dist<70 && !this.ghost
    const detailed=c.player || ctx.settings.quality==='high'
    const lod=force>=0 ? (detailed ? force : Math.max(1,force)) : dist>far ? 2 : !detailed || dist>near ? 1 : 0
    if(lod!==this.lod){
      this.body.geometry=this.parts[lod*3]; this.wheels.geometry=this.parts[lod*3+1]; this.glass.geometry=this.parts[lod*3+2]
      this.lod=lod
    }
    this.glass.material.opacity=c.player && mode==='cockpit' ? .055 : .24
    let soil=0,wet=0
    for(let i=0;i<4;i++){
      const w=c.wheels[i], side=i%2 ? 1 : -1
      this.rotation.set(-w.spin*side,w.steer+(side<0?Math.PI:0),0)
      this.matrix.makeRotationFromEuler(this.rotation).setPosition(side*spec.trackHalf,spec.wheelRadius-w.drop,i<2 ? -spec.axleFront : spec.axleRear)
      this.wheels.setMatrixAt(i,this.matrix)
      if(w.water>.02) wet++
      else if(w.contact && w.surface!=='asphalt') soil+=w.surface==='mud'?3:1
    }
    this.wheels.instanceMatrix.needsUpdate=true
    this.dirt=clamp(this.dirt+dt*(soil*Math.abs(c.speed)*.000045-wet*.39),.025,1)
    const lateral=((c.vx-this.vx)*(1-2*(c.qy*c.qy+c.qz*c.qz))+(c.vz-this.vz)*2*(c.qx*c.qz-c.qy*c.qw))/Math.max(.001,dt)
    this.vx=c.vx;this.vz=c.vz
    this.lean+=(clamp(lateral*.012,-.18,.18)-this.lean)*(1-Math.exp(-7*dt))
    // a rival that drives through the camera dissolves, so the player's car is never hidden; the ghost of a time trial is half there
    const p=ctx.camera.position, hide=this.ghost ? .58 : c.player ? 0 : 1-smooth(2.5,4.2,Math.hypot(p.x-c.px,p.z-c.pz))
    this.group.visible=hide<.99
    for(const u of this.uniforms){
      u.gone.value=hide
      u.lean.value=this.lean
      u.aboard.value=Number(c.player && mode==="cockpit")
      u.dent.value.fromArray(c.damage)
      u.drive.value.set(c.steer,clamp(c.rpm/Math.max(1,c.redline),0,1),clamp(Math.abs(c.speed)/200,0,1),ctx.time())
      u.lamps.value.set(c.brake,Number(c.gear<0),this.dirt,clamp((Math.abs(c.speed)-40)/65,0,1))
      u.dims.value.w=ctx.hour==='evening'||ctx.weather!=='clear'?2:0
    }
  }
  dispose(){
    this.group.removeFromParent()
    this.label.dispose(); this.body.material.dispose(); this.glass.material.dispose(); this.wheels.dispose()
  }
}

export class CarsView {
  private ctx: Context
  private cars: CarState[]
  private fleet: Vehicle[]
  forceLod = -1
  private constructor(ctx:Context,cars:CarState[],fleet:Vehicle[]){
    this.ctx=ctx; this.cars=cars; this.fleet=fleet
    this.update(0,'chase')
  }
  static async create(ctx: Context,cars: CarState[]) {
    const [maps,models]=await Promise.all([
      Promise.all(['trim','orm','pilot','stripe','grime','normal'].map((name,i)=>ctx.assets.texture(root+name+'.webp',{color:i===0||i===2,repeat:i===4}))),
      Promise.all(cars.map(c=>ctx.assets.gltf(root+c.spec+'.glb')))
    ])
    for(const map of maps) map.flipY=false
    return new CarsView(ctx,cars,cars.map((c,i)=>new Vehicle(ctx,c,models[i].scene,maps)))
  }
  update(dt:number,mode:CameraMode){
    for(let i=0;i<this.fleet.length;i++)this.fleet[i].update(this.ctx,this.cars[i],dt,mode,this.forceLod)
  }
  /** Shows every car of this view as a half-seen ghost. */
  asGhost(){for(const v of this.fleet) v.ghost=true; return this}
  dispose(){for(const car of this.fleet) car.dispose()}
}





