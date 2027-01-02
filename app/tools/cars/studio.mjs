import * as T from 'three'
import {CarsView} from '../../src/cars/index.ts'
import {Body} from '../../src/sim/body.ts'
import {CARS} from '../../src/sim/specs.ts'
import {Sky} from '../../src/world/sky.ts'
import {Pipeline} from '../../src/gfx/pipeline.ts'
import {U,adoptTree,install} from '../../src/gfx/shared.ts'
import {AssetStore} from '../../src/core/assets.ts'
async function render(){
 const w=510,h=300,r=new T.WebGLRenderer({preserveDrawingBuffer:true})
 r.outputColorSpace=T.LinearSRGBColorSpace;r.setSize(w,h);install()
 const pipe=new Pipeline(r,1);pipe.resize()
 const scene=new T.Scene(),camera=new T.PerspectiveCamera(25,w/h,.1,1000)
 scene.fog=new T.Fog(0,1,2)
 const sky=new Sky();sky.target.setSize(512,192)
 await sky.bake(r,'sarfaranga','noon','clear')
 scene.environment=sky.environment
 const sun=new T.DirectionalLight(U.uSunColor.value,Math.PI)
 sun.position.copy(sky.direction).multiplyScalar(12)
 sun.castShadow=r.shadowMap.enabled=true
 sun.shadow.mapSize.set(1024,1024);sun.shadow.normalBias=.012
 const floor=new T.Mesh(new T.PlaneGeometry(300,300),new T.MeshStandardMaterial({color:0xc1b199}))
 floor.rotation.x=-Math.PI/2;adoptTree(floor,false)
 scene.add(sky.mesh,sun,floor)
 const store=new AssetStore(r)
 const ctx={scene,camera,assets:{texture:(p,o)=>store.texture(p.endsWith('normal.webp')?'normal.webp':'../../public/'+p,o),gltf:p=>store.gltf(p.split('/').pop())},settings:{quality:'high'},weather:'clear',hour:'noon',adopt:o=>adoptTree(o,true),time:()=>1}
 const sheet=document.createElement('canvas');sheet.width=w*3;sheet.height=h*4
 let i=0
 for(const spec of Object.values(CARS)){
  const car=new Body(spec,i,'Test');car.number=[17,42,68,23][i]
  const view=await CarsView.create(ctx,[car]);view.forceLod=Number(new URLSearchParams(location.search).get('lod'))
  for(const [j,a] of [2.41,1.57,.21].entries()){
   const d=(j===1?3.08*spec.halfLength: j===0?6.68+1.6*(spec.halfLength-1.96):6.45+1.32*(spec.halfLength-1.96))+.26
   camera.position.set(d*Math.sin(a),j===1?1.42:2.2,d*Math.cos(a));camera.lookAt(0,j===1?.87:.68,0)
   view.update(0,'chase');pipe.render(scene,camera)
   sheet.getContext('2d').drawImage(r.domElement,j*w,i*h)
  }
  view.dispose();i++
 }
 document.body.textContent=sheet.toDataURL('image/jpeg',.95)
}
console.error=(...args)=>{throw Error(args.join(' '))}
render().catch(e=>document.body.textContent=e.stack)


