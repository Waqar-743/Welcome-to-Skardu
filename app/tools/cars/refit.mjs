// Tiny incremental refit of the first Blender export. Reuse the bevelled panels
// in the GLB while splitting the original one-piece deck into separate panels.
// A full rebuild with build.py already includes the open cockpit.
import {MeshoptDecoder as dec,MeshoptEncoder as enc} from 'meshoptimizer'
import fs from 'node:fs'
import {CARS} from '../../src/sim/specs.ts'
await Promise.all([enc.ready,dec.ready])
const ext='EXT_meshopt_compression'
const ints=(...v)=>Buffer.from(new Uint32Array(v).buffer)
for(const [id,s] of Object.entries(CARS)){
 const file='public/models/cars/'+id+'.glb'
 const b=fs.readFileSync(file),len=b.readUInt32LE(12),doc=JSON.parse(b.toString('utf8',20,20+len)),bin=b.subarray(28+len)
 if(doc.asset.extras?.refit)continue
 const blocks=doc.bufferViews.map(v=>{
   const e=v.extensions[ext]
   return bin.subarray(e.byteOffset,e.byteOffset+e.byteLength)
 })
 function read(i){
   const e=doc.bufferViews[i].extensions[ext],out=Buffer.alloc(e.count*e.byteStride)
   dec.decodeGltfBuffer(out,e.count,e.byteStride,blocks[i],e.mode)
   return out
 }
 function write(i,raw){
   const view=doc.bufferViews[i],e=view.extensions[ext]
   e.count=raw.length/e.byteStride;view.byteLength=raw.length
   blocks[i]=Buffer.from(enc.encodeGltfBuffer(raw,e.count,e.byteStride,e.mode))
 }
 for(let lod=0;lod<3;lod++){
   const pr=doc.meshes[doc.nodes.find(n=>n.name==='body'+lod).mesh].primitives[0]
   const vi=doc.accessors[pr.attributes.POSITION].bufferView,ii=doc.accessors[pr.indices].bufferView
   const verts=read(vi),indices=read(ii)
   const tile=i=>Math.floor(verts.readUInt16LE(i*24+16)/8192)+8*Math.floor(verts.readUInt16LE(i*24+18)/8192)
   let start=0
   while(start<verts.length/24 && tile(start)!==0)start++
   let end=start
   while(end<verts.length/24 && tile(end)===0)end++
   const panel=verts.subarray(start*24,end*24)
   const ids=[]
   for(let i=0;i<indices.length;i+=2){
     const q=indices.readUInt16LE(i)
     if(q>=start&&q<end)ids.push(q-start)
   }
   const lo=[10,10,10],hi=[-10,-10,-10]
   for(let i=0;i<panel.length;i+=24)for(let k=0;k<3;k++){
     const a=panel.readFloatLE(i+k*4);lo[k]=Math.min(lo[k],a);hi[k]=Math.max(hi[k],a)
   }
   if(hi[2]-lo[2]<s.halfLength*1.6)throw Error('Already open or unsupported deck')
   const chunks=[verts],extra=[]
   let nv=verts.length/24
   function copy(min,max,material,first=false,roll=0){
     const raw=Buffer.from(panel)
     for(let i=0;i<raw.length;i+=24){
       for(let k=0;k<3;k++){
         const offset=i+4*k,t=(raw.readFloatLE(offset)-lo[k])/(hi[k]-lo[k])
         raw.writeFloatLE(min[k]+(max[k]-min[k])*t,offset)
       }
       if(roll){
         const x=raw.readFloatLE(i),y=raw.readFloatLE(i+4)-(min[1]+max[1])/2
         raw.writeFloatLE(x*Math.cos(roll)-y*Math.sin(roll),i)
         raw.writeFloatLE(x*Math.sin(roll)+y*Math.cos(roll)+(min[1]+max[1])/2,i+4)
       }
       raw.writeUInt16LE(raw.readUInt16LE(i+16)+(material%8)*8192,i+16)
       raw.writeUInt16LE(raw.readUInt16LE(i+18)+Math.floor(material/8)*8192,i+18)
     }
     if(first)raw.copy(verts,start*24)
     else{chunks.push(raw);for(const q of ids)extra.push(q+nv);nv+=raw.length/24}
   }
   const w=s.halfWidth,l=s.halfLength,h=s.height/1.86*1.21,r=s.wheelRadius+.105
   copy(lo,[hi[0],hi[1],-.586],0,true)
   copy([lo[0],lo[1],.638],hi,0)
   for(const side of [-1,1]){
     const x=side*(w-.127)
     copy([x-.067,h-.095,-.632],[x+.067,h,.68],0)
     for(const [a,z] of [[-l+.105,-s.axleFront-r],[s.axleRear+r,l-.324]]){
       if(z>a)copy([x-.085,.545,a],[x+.085,h-.03,z],0)
     }
     if(!lod){
       for(let j=0;j<5;j++){
         const a=-.74-j*.062
         copy([side*(w-.033)-.007,h-.174,a],[side*(w-.033)+.007,h-.083,a+.024],5)
       }
       copy([side*.44-.046,h+.014,-.827],[side*.44+.046,h+.052,-.701],5)
       copy([side*.312-.109,.648,-l+.006],[side*.312+.109,.806,-l+.081],2)
       copy([side*.312-.087,.663,-l+.003],[side*.312+.087,.791,-l+.033],24)
       copy([side*.332-.218,h+.066,-.59],[side*.332+.218,h+.083,-.565],3)
     }
   }
   if(!lod){
     copy([-.15,s.height-.243,-.334],[.15,s.height-.149,-.279],2)
     copy([-.133,s.height-.23,-.28],[.133,s.height-.162,-.275],21)
     copy([-.014,s.height-.15,-.317],[.014,s.height-.07,-.293],5)
     if(id==='jeep'){
       copy([-.665,1.482,.663],[.665,1.524,.708],5,false,.415)
       copy([-.365,h,1.017],[.365,h+.166,1.38],25)
       for(const side of [-1,1])copy([side*.249-.029,h,1.01],[side*.249+.029,h+.171,1.39],5)
     }
   }
   for(const a of Object.values(pr.attributes))doc.accessors[a].count=nv
   doc.accessors[pr.indices].count+=extra.length
   write(vi,Buffer.concat(chunks));write(ii,Buffer.concat([indices,Buffer.from(new Uint16Array(extra).buffer)]))
 }
 doc.asset.extras={refit:true}
 const data=[]
 let raw=0,size=0
 doc.bufferViews.forEach((v,i)=>{
   const e=v.extensions[ext],block=blocks[i]
   v.byteOffset=raw;e.byteOffset=size;e.byteLength=block.length
   raw+=(v.byteLength+3)&~3;size+=(block.length+3)&~3
   data.push(block,Buffer.alloc((-block.length)&3))
 })
 doc.buffers[0].byteLength=size;doc.buffers[1].byteLength=raw
 const json=Buffer.from(JSON.stringify(doc)),j=Buffer.concat([json,Buffer.alloc((-json.length)&3,32)])
 fs.writeFileSync(file,Buffer.concat([ints(0x46546c67,2,28+j.length+size,j.length,0x4e4f534a),j,ints(size,0x004e4942),...data]))
}
