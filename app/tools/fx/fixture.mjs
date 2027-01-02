import {Scene,PerspectiveCamera,Texture} from 'three'
import {Effects} from '../../src/fx/index.ts'
import {Body} from '../../src/sim/body.ts'
import {CARS} from '../../src/sim/specs.ts'
import {CarCamera} from '../../src/cars/camera.ts'
import fs from 'node:fs'
const dir='.rig/r3-fx/'
const cases=[
  ['Tarmac 140','asphalt','clear',140,.1],
  ['Rain 120','asphalt','rain',120,.1],
  ['Sand 100','sand','clear',100,.28],
  ['Gravel 80','dirt','clear',80,.28],
  ['Snow 90','dirt','snow',90,.16],
  ['Drift 60','asphalt','clear',60,.82],
  ['Ford 40','water','rain',40,.1],
  ['Sand side','sand','clear',75,.3,true],
  ['Rain side','asphalt','rain',105,.1,true],
  ['Pack','sand','clear',90,.32,false,6]
]
let frames=[]
for (const [name,surface,weather,speed,slip,side,count=1] of cases){
  const ctx={scene:new Scene(),camera:new PerspectiveCamera(60,1.777,.18,400),settings:{camera:'chase',quality:'medium'},weather,hour:'noon',ground:{height:()=>0,waterLevel:()=>-1000,rocksNear:()=>[]},adopt:o=>o,time:()=>1,assets:{texture:async()=>new Texture()}}
  const cars=Array.from({length:count},(_,i)=>new Body(CARS.jeep,i,'FX'))
  const fx=await Effects.create(ctx,cars), cam=new CarCamera(ctx), camera=ctx.camera
  for(let frame=0;frame<=120;frame++){
    for(const c of cars){
      c.px=c.id?(c.id%2?1:-1)*1.4:0
      c.pz=(120-frame)*speed/216-c.id*5
      c.speed=speed;c.vz=-speed/3.6
      c.wheels.forEach((w,j)=>Object.assign(w,{x:c.px+(j%2?.75:-.75),y:0,z:c.pz+(j>=2?1.19:-1.19),water:surface==='water'?.24:0,surface,slip}))
    }
    cam.update(1/60,cars[0],false)
    fx.update(1/60)
  }
  if(side){camera.position.set(9,2.3,6);camera.lookAt(0,.9,4);camera.fov=45;camera.updateProjectionMatrix()}
  camera.updateMatrixWorld()
  const mesh=ctx.scene.children[1], attrs={}
  for(const key of ['origin','velocity','style','tint','shape'])attrs[key]=Array.from(mesh.geometry.attributes[key].array)
  frames.push({attrs,name,weather,cameraPosition:camera.position.toArray(),viewMatrix:camera.matrixWorldInverse.elements,projectionMatrix:camera.projectionMatrix.elements,now:fx.clock.value})
  fs.writeFileSync(dir+'vs',mesh.material.vertexShader)
  fs.writeFileSync(dir+'fs',mesh.material.fragmentShader)
  fx.dispose()
}
fs.writeFileSync(dir+'frames.json',JSON.stringify(frames))
