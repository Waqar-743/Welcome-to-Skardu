import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js'
import {MeshoptDecoder} from 'three/addons/libs/meshopt_decoder.module.js'
import fs from 'node:fs'
const publish=process.argv.includes('--publish')
const root=publish?'.rig/r3-cars/':'public/models/cars/'
const models=['jeep','wagon','pickup','compact'].map(id=>id+'.glb')
let bytes=0
for(const file of models){
 const b=fs.readFileSync(root+file)
 bytes+=b.length
 const {scene}=await new GLTFLoader().setMeshoptDecoder(MeshoptDecoder).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.length),'')
 const counts=[34000,9000,2000].map((limit,lod)=>{
  let tris=0
  for(const key of ['body','glass','wheel']){
   const g=scene.getObjectByName(key+lod).geometry
   // Each interleaved attribute sees the entire byte buffer through its own typed view.
   for(const a of Object.values(g.attributes))for(let i=0;i<a.count;i++)for(let j=0;j<a.itemSize;j++){
    if(!Number.isFinite(a.getComponent(i,j)))throw Error('Nonfinite attribute')
   }
   if(!g.index.array.every(i=>i<g.attributes.position.count))throw Error('Bad index')
   tris+=g.index.count/3*(key==='wheel'?4:1)
  }
  if(tris>limit)throw Error(file+' exceeds LOD'+lod+' limit')
  return tris
 })
 console.log(file,...counts)
}
console.log(bytes,'bytes')
if(bytes>3600000)throw Error('Fleet size exceeded')
// Keep the staged set for renders. Each destination is replaced with a complete file.
if(publish)for(const file of ['normal.webp',...models]){
 const dest='public/models/cars/'+file
 fs.copyFileSync(root+file,root+file+'.ready')
 fs.renameSync(root+file+'.ready',dest)
}
