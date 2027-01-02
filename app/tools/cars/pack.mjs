import {MeshoptEncoder as enc} from 'meshoptimizer'
import fs from 'node:fs'
await enc.ready
export function pack(model,parts){
 const ext='EXT_meshopt_compression'
 const doc={asset:{version:'2.0'},extensionsUsed:[ext,'KHR_mesh_quantization'],extensionsRequired:[ext,'KHR_mesh_quantization'],scene:0,scenes:[{nodes:[]}],nodes:[],meshes:[],accessors:[],bufferViews:[],buffers:[{byteLength:0},{byteLength:0,extensions:{[ext]:{fallback:true}}}]}
 const blocks=[]
 function add(source,n,sz,mode){
   const data=Buffer.from(enc.encodeGltfBuffer(new Uint8Array(source.buffer),n,sz,mode))
   const [file,raw]=doc.buffers
   const idx=doc.bufferViews.push({buffer:1,byteOffset:raw.byteLength,byteLength:n*sz,...(mode==='ATTRIBUTES'?{byteStride:sz}:{}),extensions:{[ext]:{buffer:0,byteOffset:file.byteLength,byteLength:data.length,byteStride:sz,count:n,mode}}})-1
   blocks.push(data,Buffer.alloc((-data.length)&3))
   file.byteLength+=(data.length+3)&~3
   raw.byteLength+=(n*sz+3)&~3
   return idx
 }
 for(const [name,vertices] of Object.entries(parts)){
   const lookup=new Map(),vs=[],ids=[]
   for(const v of vertices){
     const k=v.join(',')
     if(!lookup.has(k)){lookup.set(k,vs.length);vs.push(v)}
     ids.push(lookup.get(k))
   }
   const n=vs.length,b=Buffer.alloc(n*24),lo=[9,9,9],hi=[-9,-9,-9]
   vs.forEach((v,i)=>{
     for(let j=0;j<3;j++){
       b.writeFloatLE(v[j],i*24+j*4)
       lo[j]=Math.min(lo[j],Math.fround(v[j])); hi[j]=Math.max(hi[j],Math.fround(v[j]))
       b.writeInt8(Math.round(v[j+3]*127),i*24+12+j)
       b.writeUInt8(Math.min(255,Math.round(v[j+8]*255)),i*24+20+j)
     }
     for(let j=0;j<2;j++)b.writeUInt16LE(Math.round(v[j+6]*65535),i*24+16+2*j)
     b[i*24+23]=255
   })
   const view=add(b,n,24,'ATTRIBUTES')
   const attr=(byteOffset,type,componentType,extra={normalized:true})=>doc.accessors.push({bufferView:view,count:n,byteOffset,type,componentType,...extra})-1
   const attributes={POSITION:attr(0,'VEC3',5126,{min:lo,max:hi}),NORMAL:attr(12,'VEC3',5120),TEXCOORD_0:attr(16,'VEC2',5123),COLOR_0:attr(20,'VEC3',5121)}
   const indices=doc.accessors.push({bufferView:add(new Uint16Array(ids),ids.length,2,'TRIANGLES'),componentType:5123,count:ids.length,type:'SCALAR'})-1
   doc.scenes[0].nodes.push(doc.nodes.length)
   doc.nodes.push({name,mesh:doc.meshes.push({primitives:[{attributes,indices}]})-1})
 }
 const json=Buffer.from(JSON.stringify(doc)),j=Buffer.concat([json,Buffer.alloc((-json.length)&3,32)])
 const bin=Buffer.concat(blocks)
 const ints=(...v)=>Buffer.from(new Uint32Array(v).buffer)
 fs.writeFileSync('.rig/r3-cars/'+model+'.glb',Buffer.concat([ints(0x46546c67,2,28+j.length+bin.length,j.length,0x4e4f534a),j,ints(bin.length,0x004e4942),bin]))
}


