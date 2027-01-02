import { DynamicDrawUsage, InstancedBufferAttribute, InstancedMesh, PlaneGeometry, Quaternion, ShaderMaterial, Vector3, type Texture } from 'three'
import type { Context } from '../core/context.ts'
import { clamp, random, type CarState, type SimEvent } from '../core/types.ts'
import { vertex, fragment } from './shaders.ts'
import { shared } from '../gfx/shared.ts'
import { CARS } from '../sim/specs.ts'
import { Tracks } from './tracks.ts'

const limit=896 // pool shared across six cars, including collision bursts
const contacts=limit-32-24 // one attached puff per tyre, then 32 light flashes
const streams=contacts-24 // one spray fan per tyre, after the free trail pool
const wind=.76 // eastward drift in metres per second
const rgb={
  sand:0xbdad97,dirt:0x998e84,grass:0x967644,mud:0x533421,rock:0x94867a,gravel:0xb09b80,
  asphalt:0xbfc1c5,water:0xebf6ff,snow:0xf4fbff
}
function attr(){return new InstancedBufferAttribute(new Float32Array(4*limit),4).setUsage(DynamicDrawUsage)}
export class Effects {
  private ctx:Context
  private cars:CarState[]
  private tracks:Tracks
  private origin=attr()
  private velocity=attr()
  private style=attr()
  private tint=attr()
  private shape=new InstancedBufferAttribute(new Float32Array(2*limit),2).setUsage(DynamicDrawUsage)
  private player={value:new Vector3()}
  private phase:Float32Array
  private cursor=0
  private glow=0
  private clock={value:0}
  private mesh:InstancedMesh<PlaneGeometry,ShaderMaterial>
  private rand=random(292)
  private wet:Float32Array
  private gas:Float32Array
  private q=new Quaternion()
  private p=new Vector3()
  private constructor(ctx:Context,cars:CarState[],sheet:Texture){
    this.ctx=ctx;this.cars=cars
    this.tracks=new Tracks(ctx,cars.length)
    this.wet=new Float32Array(cars.length);this.gas=new Float32Array(cars.length)
    this.phase=Float32Array.from({length:cars.length*4},(_,i)=>(i*.618)%1)
    const geometry=new PlaneGeometry()
    geometry.setAttribute('shape',this.shape)
    geometry.setAttribute('origin',this.origin);geometry.setAttribute('velocity',this.velocity)
    geometry.setAttribute('style',this.style);geometry.setAttribute('tint',this.tint)
    this.mesh=new InstancedMesh(geometry,new ShaderMaterial({
      vertexShader:vertex,fragmentShader:fragment,uniforms:{...shared(),player:this.player,now:this.clock,sheet:{value:sheet}},
      premultipliedAlpha:true,transparent:true,depthWrite:false
    }),limit)
    this.mesh.frustumCulled=false;this.mesh.renderOrder=3
    ctx.scene.add(ctx.adopt(this.mesh,{cast:false}))
  }
  static async create(ctx:Context,cars:CarState[]){
    return new Effects(ctx,cars,await ctx.assets.texture('fx/roost.webp',{color:false}))
  }
  private emit(x:number,y:number,z:number,vx:number,vy:number,vz:number,cell:number,colour:number,size:number,life:number,growth:number,gravity:number,angle:number,light=1,opacity=1,aspect=1,slot?:number,age=0){
    const i=slot??(cell===18 ? limit-32+this.glow++%32 : this.cursor++%streams)
    this.shape.setXY(i,opacity,aspect)
    this.origin.setXYZW(i,x,y,z,this.clock.value-age)
    this.velocity.setXYZW(i,vx,vy,vz,life)
    this.style.setXYZW(i,cell,size,growth,gravity)
    const r=(colour>>16)/255,g=((colour>>8)&255)/255,b=(colour&255)/255
    this.tint.setXYZW(i,r*r*light,g*g*light,b*b*light,angle)
  }
  update(dt:number){
    const player=this.cars[0]
    this.player.value.set(player.px,player.py+.88,player.pz)
    this.clock.value+=dt
    this.tracks.update(dt,this.cars)
    const camera=this.ctx.camera.position, rnd=this.rand
    for(let i=0;i<this.cars.length;i++){
      const c=this.cars[i],s=CARS[c.spec]
      const d2=(c.px-camera.x)**2+(c.pz-camera.z)**2
      if(d2>105*105)continue
      const speed=clamp(Math.abs(c.speed)/85,0,1.45)
      const rate=dt*(c.player?1:d2>1100?.17:.36)*(this.ctx.settings.quality==='low'?.6:1)
      const blown=this.ctx.map==='sarfaranga'?this.ctx.ground.track.sandAt(c.s):0
      this.q.set(c.qx,c.qy,c.qz,c.qw)
      this.wet[i]=Math.max(0,this.wet[i]-dt)
      for(let j=0;j<4;j++){
        const w=c.wheels[j], k=i*4+j
        if(!w.contact){this.phase[k]=0;continue}
        const x=w.x,y=w.y,z=w.z, rear=j>=2, side=j%2?1:-1
        const snow=this.ctx.weather==='snow', rain=this.ctx.weather==='rain'
        const flood=w.water>.025 || w.surface==='water'
        const slip=Math.max(w.slip,c.drifting?.65:0)
        const road=w.surface==='asphalt'&&!snow
        const mud=w.surface==='mud'
        const smoke=road&&!rain&&rear&&slip>.29
        const haze=road&&!rain&&!smoke
        const mist=rain&&!flood
        const power=clamp(speed*1.55+(smoke?slip:0),0,1)
        if(flood)this.wet[i]=2.35
        else if(this.wet[i]>0 && rnd()<rate*4)this.emit(x,y+.31,z,0,0,0,17,rgb.water,.064,.275,0,4.9,.1)
        if(power<.02)continue
        const color=flood||mist?rgb.water:snow?rgb.snow:smoke?rgb.asphalt:haze?rgb.sand:rgb[w.surface]
        const strength=haze?.19+.22*blown:smoke?.28+slip*.39:mist?-.145:mud?.24:.63
        const opacity=strength*power*(rear?1:.56)*(c.player?1:.72)
        const size=(.83+speed*.37+slip*.27)*(haze?.85:mist?.94:1.21)
        const aspect=haze?.42:mist?.54:smoke?.9:.81
        const h=y+(flood?Math.max(.025,w.water):0)
        // A contact layer follows each tyre even between distance-spaced emissions.
        this.p.set(side*(flood?.51:.13),0,(c.speed<0?-1:1)*.32).applyQuaternion(this.q)
        const pulse=Math.sin(this.clock.value*19+k*1.7)
        this.emit(x+this.p.x,h,z+this.p.z,0,0,0,flood?8+j:smoke?3:mist?6:2,color,
          (flood?1.42+speed: size)*(1+.06*pulse),.09,0,0,side*(flood?.09:.24)+pulse*.12,1,
          flood?power*.88:opacity*1.23,flood?.93:aspect,contacts+k)
        if(mist || haze){
          this.p.set(side*.29,.24,(c.speed<0?-1:1)*(1.1+speed*1.15)).applyQuaternion(this.q)
          this.emit(x,h+.035,z,this.p.x-c.vx*.02,this.p.y+.14,this.p.z-c.vz*.02,
            mist?4:0,color,size*1.12,.09,-1,0,0,1,opacity*1.55,aspect,streams+k)
        }
        const step=rate*(rear?1:.48)*Math.min(flood?18:34,4+Math.abs(c.speed)/4.4+slip*9)
        this.phase[k]+=step
        while(this.phase[k]>=1){
          this.phase[k]--
          const age=dt*this.phase[k]/step
          const px=x-c.vx*age,pz=z-c.vz*age,py=h-c.vy*age
          if(flood){
            this.p.set(side*(2.3+speed*2.9),0,j<2?-.7:1.2).applyQuaternion(this.q)
            this.emit(px,py,pz,this.p.x,1.4+speed*2.4,this.p.z,8+Math.floor(4*rnd()),rgb.water,1+speed*.6,.65,.91,5,side*.11,1,.78*power,.96,undefined,age)
            this.emit(px,py,pz,.32,.56,.1,4,rgb.water,1.25,.85,1.8,0,.22,1,-.24*power,.39)
            if(rear && rnd()<.45)this.emit(px,py+.025,pz,0,0,0,16,rgb.water,.91,1.12,2.5,0,0)
            this.emit(px,py,pz,this.p.x*1.34,2+4*rnd(),this.p.z,17,rgb.water,.145,.82,0,5,side*.56,2)
            continue
          }
          const lift=mist?.48:haze?.33:smoke?1.08:.96
          const drift=side*(.54+slip+rnd()*.58)
          this.p.set(drift,0,.31).applyQuaternion(this.q)
          const life=mud?.59:mist||haze?.84+rnd()*.37:1.43+rnd()*.55
          const cell=2*Math.floor(rnd()*4)+(smoke?1:0)
          this.emit(px,py,pz,this.p.x+wind,lift*(.72+rnd()*.66),this.p.z,cell,color,size*(.84+.36*rnd()),life,
            haze?1.6:mist?2.1:2.75,.08,rnd()*.85-.425,1,opacity,aspect,undefined,age)
          if(rear && (mist||(!road&&!snow)) && rnd()<.54){
            this.emit(px,py+.095,pz,this.p.x*1.5-c.vx*.096,.8+rnd()*(mist?1.3:3),this.p.z*1.5-c.vz*.096,
              12+Math.floor(rnd()*4),color,mud?1.18:.87,.62,.57,5,side*.62,1,mist?-.19:.42)
            if(mud)this.emit(px,py+.12,pz,this.p.x,2.4,this.p.z,19,color,.16,.61,0,4.9,rnd()*3)
          }
        }
      }
      if(c.health<45 && rnd()<rate*19){
        this.p.set(.22,1.19,-s.axleFront).applyQuaternion(this.q)
        this.emit(c.px+this.p.x,c.py+this.p.y,c.pz+this.p.z,.63,1.73,.08,1,0x433e39,.77,1.71,2.7,0,rnd())
      }
      if(this.gas[i]>.66 && c.throttle<.26 && c.rpm>3600){
        this.p.set(.56,.41,s.halfLength-.07).applyQuaternion(this.q)
        this.emit(c.px+this.p.x,c.py+this.p.y,c.pz+this.p.z,0,.14,0,18,0xff8841,.69,.122,0,0,0,8)
      }
      this.gas[i]=c.throttle
      if(d2<850){
        for(let side=-1;side<=1;side+=2){
          const rear=camera.x-c.px, south=camera.z-c.pz
          this.p.set(0,0,1).applyQuaternion(this.q)
          const tail=this.p.x*rear+this.p.z*south>0
          if(tail && c.brake<.1 && c.gear>=0)continue
          if(!tail && this.ctx.weather==='clear' && this.ctx.hour==='noon')continue
          this.p.set(side*(s.halfWidth-(tail?.186:.246)),tail?.93:.94,tail?s.halfLength-.224:-s.halfLength+.032).applyQuaternion(this.q)
          this.emit(c.px+this.p.x,c.py+this.p.y,c.pz+this.p.z,0,0,0,18,tail&&c.gear>=0?0xff2510:0xffecc2,tail?.43:.68,Math.min(dt*.91,.016),0,0,0,5)
        }
      }
    }
    this.shape.needsUpdate=this.origin.needsUpdate=this.velocity.needsUpdate=this.style.needsUpdate=this.tint.needsUpdate=true
  }
  event(e:SimEvent){
    const rnd=this.rand
    if(e.type==='hit'){
      for(let j=0;j<Math.min(35,e.strength*2);j++){
        const bit=j%4===0 && e.strength>7
        this.emit(e.x,e.y+.1,e.z,e.nx*2+(rnd()-.5)*8,1+rnd()*4,e.nz*2+(rnd()-.5)*8,bit?19:17,bit?0x333337:0xffaa42,bit?.26:.17,.48+rnd()*.42,0,5,rnd()*5,bit?1:8)
      }
    }else if(e.type==='splash'||e.type==='land'){
      const c=this.cars[e.car]
      for(const w of c.wheels) this.emit(w.x,w.y+w.water+.12,w.z,0,1.26,0,e.type==='splash'?8:4,rgb[w.surface],1.1,.76,1.3,.72,rnd()-.5)
    }
  }
  dispose(){
    this.tracks.dispose();this.mesh.removeFromParent();this.mesh.dispose()
    this.mesh.geometry.dispose();this.mesh.material.dispose()
  }
}


