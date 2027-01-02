// Run from app with Node 22 --experimental-strip-types, ffmpeg on PATH.
import {grid,gunzip} from '../../src/map/codec.ts'
import {readFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
for(const id of ['sarfaranga','deosai']){
 const read=f=>readFileSync('public/data/'+id+'/'+f)
 const h=grid(await gunzip(Uint8Array.from(read('near.bin')).buffer),1537,1/256)
 const s=JSON.parse(read('stage.json'))
 const a=Math.min(...s.x),b=Math.max(...s.x),c=Math.min(...s.z),d=Math.max(...s.z)
 const scale=Math.max(b-a,d-c)/360
 const pixels=Buffer.alloc(400*400)
 for(let y=0;y<400;y++)for(let x=0;x<400;x++){
 const i=Math.round(((a+b)/2+(x-200)*scale-2816)/2)
 const j=Math.round(((c+d)/2+(y-200)*scale+5120)/2)
 if(i<3||j<3||i>1533||j>1533)continue
 const k=i+j*1537,slope=h[k+3]-h[k-3]+h[k+4611]-h[k-4611]
 pixels[x+400*y]=Math.min(255,Math.max(0,93+13*slope+(h[k]%8<.45?70:0)))
 }
 execFileSync('ffmpeg',['-loglevel','error','-y','-f','rawvideo','-pixel_format','gray','-video_size','400x400','-i','-','-frames:v','1','public/ui/'+id+'-relief.webp'],{input:pixels})
}
