import { clamp, lerp, type CarState } from '../core/types.ts'
import { Body } from './body.ts'
import { CARS, CAR_IDS } from './specs.ts'
import { NEAR } from '../map/ground.ts'

const size=14,header=8,capacity=2999990
const tau=Math.PI*2
const mixAngle=(a:number,b:number,t:number)=>a+Math.atan2(Math.sin(b-a),Math.cos(b-a))*t
// Position at 5 cm horizontally and 2 cm vertically. Rotation, wheel travel and telemetry are quantized.
function encode(d:DataView,i:number,b:Body){
  d.setUint16(i,(b.px-NEAR.x+64)*20);d.setUint16(i+2,(b.pz-NEAR.z+64)*20);d.setInt16(i+4,b.py*50)
  d.setUint16(i+6,b.yaw*65536/tau);d.setInt8(i+8,b.pitch*127);d.setInt8(i+9,b.roll*40)
  d.setInt8(i+10,b.steer*127);d.setInt8(i+11,b.speed*.5)
  d.setUint8(i+12,Math.round(b.health)|(b.drifting?128:0))
  let bits=0
  for(let j=0;j<4;j++)bits|=clamp(Math.round(b.wheels[j].drop*6)+1,0,3)<<(2*j)
  d.setUint8(i+13,bits)
}
function decode(d:DataView,i:number,j:number,f:number,b:Body,metres:number){
  b.px=NEAR.x-64+lerp(d.getUint16(i),d.getUint16(j),f)/20
  b.pz=NEAR.z-64+lerp(d.getUint16(i+2),d.getUint16(j+2),f)/20
  b.py=lerp(d.getInt16(i+4),d.getInt16(j+4),f)/50
  b.yaw=mixAngle(d.getUint16(i+6)*tau/65536,d.getUint16(j+6)*tau/65536,f)
  b.pitch=lerp(d.getInt8(i+8),d.getInt8(j+8),f)/127
  b.roll=lerp(d.getInt8(i+9),d.getInt8(j+9),f)/40
  b.steer=lerp(d.getInt8(i+10),d.getInt8(j+10),f)/127
  b.speed=lerp(d.getInt8(i+11),d.getInt8(j+11),f)*2
  b.health=d.getUint8(i+12)&127;b.drifting=!!(d.getUint8(i+12)&128)
  b.pose()
  const s=Math.sin(b.yaw),c=Math.cos(b.yaw),m=b.model
  b.vx=s*b.speed/3.6;b.vz=-c*b.speed/3.6;b.vy=0
  for(let k=0;k<4;k++){
    const w=b.wheels[k],a=k<2?m.axleFront:-m.axleRear,h=(k%2?1:-1)*m.trackHalf
    w.drop=(lerp((d.getUint8(i+13)>>(2*k))&3,(d.getUint8(j+13)>>(2*k))&3,f)-1)/6
    w.x=b.px+s*a+c*h;w.z=b.pz-c*a+s*h;w.y=b.py+b.pitch*a+b.roll*h-w.drop
    w.steer=k<2?-.2*b.steer:0;w.spin=metres/m.wheelRadius;w.slip=b.drifting?1:0
  }
}
export class Replay {
  private data:DataView
  private cars:Body[]
  private stride:number
  private count=0
  private cursor=0
  private metres=new Float64Array(7)
  private saved:Body[]=[]
  private playbackOnly=false
  // Restore the live car in place so views can retain wheel references across a seek.
  resume(){
    if(!this.saved.length)return
    for(const b of this.cars){
      const wheels=b.wheels,copy=this.saved[b.id]
      Object.assign(b,copy);b.wheels=wheels
      for(let j=0;j<4;j++)Object.assign(wheels[j],copy.wheels[j])
    }
    this.saved.length=0
  }
  duration=0
  constructor(cars:Body[],buffer?:ArrayBuffer){
    this.cars=cars;this.stride=size*cars.length
    this.data=new DataView(buffer??new ArrayBuffer(capacity))
    if(buffer){this.playbackOnly=true;this.count=(buffer.byteLength-header)/this.stride;this.duration=(this.count-1)/20}
    else{this.data.setUint32(0,0x52533301);this.data.setUint8(4,CAR_IDS.indexOf(cars[0].spec))}
  }
  get bytes(){return header+this.count*this.stride}
  record(){
    if(this.bytes+this.stride>this.data.byteLength)return
    let i=this.bytes
    for(const b of this.cars){encode(this.data,i,b);i+=size}
    this.duration=this.count++/20
  }
  seek(t:number){
    if(!this.count || !Number.isFinite(t))return
    const u=clamp(t*20,0,this.count-1),a=Math.floor(u),f=u-a
    if(!this.playbackOnly && !this.saved.length){
      for(const b of this.cars){
        const copy=new Body(b.model,b.id,b.name),wheels=copy.wheels
        Object.assign(copy,b);copy.wheels=wheels
        for(let j=0;j<4;j++)Object.assign(wheels[j],b.wheels[j])
        this.saved.push(copy)
      }
    }
    const direction=Math.sign(a-this.cursor)
    while(this.cursor!==a){
      let offset=header+(this.cursor+(direction<0?-1:0))*this.stride+11
      for(const b of this.cars){
        this.metres[b.id]+=direction*this.data.getInt8(offset)/36
        offset+=size
      }
      this.cursor+=direction
    }
    let i=header+a*this.stride
    for(const b of this.cars){decode(this.data,i,a===this.count-1?i:i+this.stride,f,b,this.metres[b.id]+f*this.data.getInt8(i+11)/36);i+=size}
  }
  exportGhost(){
    if(!this.count)return null
    const out=new Uint8Array(header+this.count*size),src=new Uint8Array(this.data.buffer)
    out.set(src.subarray(0,header))
    for(let i=0;i<this.count;i++)out.set(src.subarray(header+i*this.stride,header+i*this.stride+size),header+i*size)
    return out.buffer
  }
  static ghost(buffer:ArrayBuffer|null){
    if(!buffer || buffer.byteLength<header+size || buffer.byteLength>capacity || (buffer.byteLength-header)%size)return null
    const d=new DataView(buffer),id=CAR_IDS[d.getUint8(4)]
    if(!id || d.getUint32(0)!==0x52533301)return null
    const car=new Body(CARS[id],6,'Ghost')
    return {car,replay:new Replay([car],buffer)}
  }
}

// Drawing uses the same public objects, but cannot change the next physics step.
export class Frame {
  pose=new Float64Array(7+4*6)
  save(b:CarState){
    const p=this.pose
    p[0]=b.px;p[1]=b.py;p[2]=b.pz;p[3]=b.qx;p[4]=b.qy;p[5]=b.qz;p[6]=b.qw
    let i=7
    for(const w of b.wheels){p[i++]=w.x;p[i++]=w.y;p[i++]=w.z;p[i++]=w.drop;p[i++]=w.steer;p[i++]=w.spin}
  }
  draw(b:CarState,next:Frame,t:number){
    const p=this.pose,q=next.pose
    b.px=lerp(p[0],q[0],t);b.py=lerp(p[1],q[1],t);b.pz=lerp(p[2],q[2],t)
    const sign=p[3]*q[3]+p[4]*q[4]+p[5]*q[5]+p[6]*q[6]<0?-1:1
    b.qx=lerp(p[3]*sign,q[3],t);b.qy=lerp(p[4]*sign,q[4],t);b.qz=lerp(p[5]*sign,q[5],t);b.qw=lerp(p[6]*sign,q[6],t)
    const len=Math.hypot(b.qx,b.qy,b.qz,b.qw)
    b.qx/=len;b.qy/=len;b.qz/=len;b.qw/=len
    for(let j=0;j<4;j++){
      const w=b.wheels[j],i=7+j*6
      w.x=lerp(p[i],q[i],t);w.y=lerp(p[i+1],q[i+1],t);w.z=lerp(p[i+2],q[i+2],t)
      w.drop=lerp(p[i+3],q[i+3],t);w.steer=lerp(p[i+4],q[i+4],t);w.spin=lerp(p[i+5],q[i+5],t)
    }
  }
}
