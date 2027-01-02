// Geometry-only silhouette test. No canvas, browser, lighting engine or texture decoding.
import {GLTFLoader} from 'three/addons/loaders/GLTFLoader.js'
import {MeshoptDecoder} from 'three/addons/libs/meshopt_decoder.module.js'
import {CARS} from '../../src/sim/specs.ts'
import {deflateSync,crc32} from 'node:zlib'
import fs from 'node:fs'
const id=process.argv[2]||'jeep',spec=CARS[id],lod=Number(process.argv[3]||0)
const b=fs.readFileSync('public/models/cars/'+id+'.glb')
const {scene}=await new GLTFLoader().setMeshoptDecoder(MeshoptDecoder).parseAsync(b.buffer.slice(b.byteOffset,b.byteOffset+b.length),'')
const palette='f57716 fff1cf 16293b 28282a bbc0ba 515960 d93221 f5faf2 ff9c24 343941 747043 84adc4 fffbe9 14212c f57716 14161a f44924 29282a 465366 202020 dbac83 e3e9ec b30f0c dce3df fff8dc 837560 d7c9ad 26272a'.split(' ').map(x=>parseInt(x,16))
const w=900,h=540,row=w*3+1,pixels=Buffer.alloc(row*h,210),depth=new Float32Array(w*h).fill(-100)
for(let y=0;y<h;y++)pixels[y*row]=0
for(const [i,a] of [2.35,-.65,Math.PI/2,0].entries()){
 const c=Math.cos(a),s=Math.sin(a),scale=173/spec.halfLength
 function draw(name,side=0,z0=0){
  const g=scene.getObjectByName(name+lod).geometry
  const {position:p,uv,normal:n}=g.attributes
  const pts=Array.from({length:p.count},(_,j)=>{
    const x=side?side*(spec.trackHalf+p.getX(j)):p.getX(j),y=p.getY(j)+(side?spec.wheelRadius:0)-.94,z=z0+(side?side:1)*p.getZ(j)
    const d=x*s+z*c
    const k=Math.floor(8*uv.getX(j))+8*Math.floor(8*uv.getY(j))
    const light=.8+.27*n.getY(j)+.19*n.getX(j)*(side||1)-.17*n.getZ(j)
    return [(i%2+.5)*w/2+(x*c-z*s)*scale,((i>>1)+.5)*h/2+(.21*d-y)*scale,d+.21*y,palette[k]||0x765543,light]
  })
  for(let j=0;j<g.index.count;j+=3){
    const [ax,ay,az,col,l]=pts[g.index.getX(j)],[bx,by,bz]=pts[g.index.getX(j+1)],[cx,cy,cz]=pts[g.index.getX(j+2)]
    const det=(bx-ax)*(cy-ay)-(cx-ax)*(by-ay)
    if(!det)continue
    for(let y=Math.ceil(Math.min(ay,by,cy));y<=Math.max(ay,by,cy);y++)
    for(let x=Math.ceil(Math.min(ax,bx,cx));x<=Math.max(ax,bx,cx);x++){
      const u=((x-ax)*(cy-ay)-(y-ay)*(cx-ax))/det,v=((y-ay)*(bx-ax)-(x-ax)*(by-ay))/det
      if(u<0||v<0||u+v>1)continue
      const z=az+u*(bz-az)+v*(cz-az)
      if(depth[y*w+x]>=z)continue
      depth[y*w+x]=z
      for(let k=0;k<3;k++)pixels[y*row+1+x*3+k]=Math.min(255,((col>>(16-k*8))&255)*l)
    }
  }
 }
 draw('body')
 for(const side of [-1,1])for(const z of [-spec.axleFront,spec.axleRear])draw('wheel',side,z)
}
function int(i){const b=Buffer.alloc(4);b.writeUInt32BE(i);return b}
function chunk(name,data){const bytes=Buffer.concat([Buffer.from(name),data]);return Buffer.concat([int(data.length),bytes,int(crc32(bytes))])}
fs.writeFileSync('tools/cars/'+id+'-shape.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([int(w),int(h),Buffer.from([8,2,0,0,0])])),chunk('IDAT',deflateSync(pixels)),chunk('IEND',Buffer.alloc(0))]))
