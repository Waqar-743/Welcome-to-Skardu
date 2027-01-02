// Short CPU smoke test. No renderer, shader compilation or GPU time included.
import { Scene, PerspectiveCamera, Texture, Vector3 } from 'three'
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js'
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js'
import { readFile } from 'node:fs/promises'
import { CarsView, CarCamera } from '../../src/cars/index.ts'
import { Effects } from '../../src/fx/index.ts'
import { Body } from '../../src/sim/body.ts'
import { CARS } from '../../src/sim/specs.ts'
globalThis.document={createElement:()=>({getContext:()=>({fillRect(){},fillText(){},translate(){}})})}
const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder)
const ctx={scene:new Scene(),camera:new PerspectiveCamera(),settings:{camera:'chase',shake:true,quality:'medium'},weather:'clear',hour:'noon',sun:new Vector3(0,1,0),
  ground:{height:()=>0,waterLevel:()=>-1000,rocksNear:()=>[]},adopt:o=>o,time:()=>1,
  assets:{texture:async()=>new Texture(),gltf:async url=>{
    const b=await readFile('public/'+url)
    return loader.parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.length),'')
  }}}
const cars=Array.from({length:6},(_,i)=>new Body(Object.values(CARS)[i%4],i,'Test'))
const view=await CarsView.create(ctx,cars),fx=await Effects.create(ctx,cars),cam=new CarCamera(ctx)
const dt=1/60
const times=[]
for(let k=0;k<850;k++){
  for(const c of cars){
    c.pz=-k*.48-c.id*6;c.speed=104;c.vz=-28;c.steer=Math.sin(k*.02)
    for(const w of c.wheels){w.spin+=1;w.z=c.pz;w.surface='sand';w.slip=.63}
  }
  const a=performance.now()
  cam.update(dt,cars[0],false)
  view.update(dt,'chase')
  const b=performance.now()
  fx.update(dt)
  if(k>249)times.push([b-a,performance.now()-b])
}
for(let i=0;i<2;i++){
  const list=times.map(t=>t[i]).sort((a,b)=>a-b)
  console.log(i?'fx':'camera+cars','ms median',list[300].toFixed(4),'p95',list[570].toFixed(4))
}
let draws=0,tris=0
ctx.scene.traverse(o=>{if(o.isMesh){draws++;tris+=o.geometry.index.count/3*(o.count||1)}})
console.log(draws,'main pass draws',tris,'triangles including FX')
// Exercise the runtime policy without forcing LODs through the sandbox.
const rival=view.fleet[1],c=cars[1]
for(const [quality,distance,lod] of [['medium',10,1],['high',30,0],['high',31,1],['high',76,2]]){
  ctx.settings.quality=quality
  ctx.camera.position.set(c.px,c.py,c.pz+distance)
  view.update(dt,'chase')
  if(rival.body.geometry!==rival.parts[lod*3])throw Error('Rival LOD')
}
for(const [hour,weather,intensity] of [['noon','clear',0],['evening','clear',2],['morning','rain',2],['noon','snow',2]]){
  ctx.hour=hour;ctx.weather=weather
  view.update(dt,'chase')
  if(rival.uniforms[0].dims.value.w!==intensity)throw Error('Headlamp state')
}
console.log('Rival LOD and lamp policy passed')
view.dispose();fx.dispose()
if(ctx.scene.children.length)throw Error('scene leak')

