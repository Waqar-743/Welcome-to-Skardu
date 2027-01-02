import { clamp, type SimEvent } from '../core/types.ts'
import type { Ground, Rock } from '../map/ground.ts'
import type { Body } from './body.ts'
import { dt, tune as k } from './tuning.ts'
export interface Solid { x:number; z:number; r:number }

function impact(a:Body,b:Body|null,nx:number,nz:number,depth:number,x:number,z:number,events:SimEvent[]){
  const ma=a.model.mass,mb=b?b.model.mass:Infinity
  const f=1/(1+ma/mb),d=depth+.002
  a.px-=nx*d*f; a.pz-=nz*d*f
  if(b){b.px+=nx*d*(1-f);b.pz+=nz*d*(1-f)}
  const vx=a.vx-(b?.vx||0),vz=a.vz-(b?.vz||0),speed=vx*nx+vz*nz
  if(speed<=0)return
  const tangent=clamp(vz*nx-vx*nz,-k.friction*speed,k.friction*speed)
  const ix=(speed*(1+k.bounce)*nx-tangent*nz)*ma*f,iz=(speed*(1+k.bounce)*nz+tangent*nx)*ma*f
  a.vx-=ix/ma;a.vz-=iz/ma
  a.crashYaw-=clamp(((x-a.px)*iz-(z-a.pz)*ix)/a.inertia[1],-5,5)
  if(b){
    b.vx+=ix/mb;b.vz+=iz/mb
    b.crashYaw+=clamp(((x-b.px)*iz-(z-b.pz)*ix)/b.inertia[1],-5,5)
  }
  const id=b?.id??6
  if(speed>.65 && a.hitWait[id]<=0){
    a.hitWait[id]=k.contactGap
    a.hurt(speed*f,nx,nz); b?.hurt(speed*(1-f),-nx,-nz)
    events.push({type:'hit',car:a.id,other:b?.id??-1,strength:speed,x,y:a.py+.65,z,nx,nz})
  }
}
function pair(a:Body,b:Body,events:SimEvent[]){
  const dx=b.px-a.px,dz=b.pz-a.pz
  if(dx*dx+dz*dz>32 || Math.abs(a.py-b.py)>1.6)return
  const as=Math.sin(a.yaw),ac=Math.cos(a.yaw),bs=Math.sin(b.yaw),bc=Math.cos(b.yaw)
  let depth=Infinity,nx=0,nz=0
  for(let i=0;i<4;i++){
    const x=i===0?ac:i===1?as:i===2?bc:bs,z=i===0?as:i===1?-ac:i===2?bs:-bc
    const ra=Math.abs(x*ac+z*as)*a.model.halfWidth+Math.abs(x*as-z*ac)*a.model.halfLength
    const rb=Math.abs(x*bc+z*bs)*b.model.halfWidth+Math.abs(x*bs-z*bc)*b.model.halfLength
    const p=x*dx+z*dz,overlap=ra+rb-Math.abs(p)
    if(overlap<=0)return
    if(overlap<depth){depth=overlap; nx=p<0?-x:x;nz=p<0?-z:z}
  }
  impact(a,b,nx,nz,depth,a.px+dx*.5,a.pz+dz*.5,events)
}
function solid(a:Body,r:Solid,events:SimEvent[]){
  const dx=r.x-a.px,dz=r.z-a.pz
  if(dx*dx+dz*dz>(r.r+3)**2)return
  const s=Math.sin(a.yaw),c=Math.cos(a.yaw),w=a.model.halfWidth,l=a.model.halfLength
  const x=c*dx+s*dz,z=s*dx-c*dz
  let h=x-clamp(x,-w,w),v=z-clamp(z,-l,l),d=Math.sqrt(h*h+v*v)
  if(d>=r.r)return
  if(d<.0001){
    if(w-Math.abs(x)<l-Math.abs(z)){h=Math.sign(x)||1;d=Math.abs(x)-w}
    else{v=Math.sign(z)||1;d=Math.abs(z)-l}
  }else{h/=d;v/=d}
  impact(a,null,c*h+s*v,s*h-c*v,r.r-d,r.x,r.z,events)
}
export class Contacts {
  rocks:Rock[]=[]
  cells=new Map<number,Solid[]>()
  set(list:Solid[]){
    this.cells.clear()
    for(const r of list){
      const pad=r.r+3
      for(let i=Math.floor((r.x-pad)/24);i<=Math.floor((r.x+pad)/24);i++)
        for(let j=Math.floor((r.z-pad)/24);j<=Math.floor((r.z+pad)/24);j++){
          const key=i*65536+j
          if(!this.cells.has(key))this.cells.set(key,[])
          this.cells.get(key)!.push(r)
        }
    }
  }
  resolve(g:Ground,cars:Body[],events:SimEvent[]){
    for(const a of cars){
      if(a.finished || a.wrecked)continue
      for(let i=0;i<7;i++)a.hitWait[i]-=dt
      for(let j=a.id+1;j<cars.length;j++){
        const b=cars[j]
        if(!b.finished && !b.wrecked)pair(a,b,events)
      }
      for(const r of g.rocksNear(a.px,a.pz,5,this.rocks))if(a.py<r.y+r.r*1.5)solid(a,r,events)
      const cell=this.cells.get(Math.floor(a.px/24)*65536+Math.floor(a.pz/24))
      if(cell)for(const r of cell)solid(a,r,events)
    }
  }
}
