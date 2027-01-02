import { baked } from './baked.ts'
import { buildLine, signature } from './line.ts'
import { clamp, type Controls, type RaceOptions } from '../core/types.ts'
import type { Ground, Rock } from '../map/ground.ts'
import type { Body } from './body.ts'
import { lock } from './physics.ts'
import { tune } from './tuning.ts'
import type { Contacts } from './collision.ts'

export const names=['WAQAR AHMED','Tserin','Shafal','Rongzin','Nayal','Zarmin']
export class Plan {
  speed:Float32Array; line:Float32Array
  notes:{s:number;note:string}[]=[]
  constructor(g:Ground,o:RaceOptions){
    const t=g.track,n=t.count,f=t.file
    const entry=baked[g.id],speed=this.speed=new Float32Array(n)
    const line=this.line=signature(g)===entry.key ? new Float32Array(Uint8Array.from(atob(entry.data),c=>c.charCodeAt(0)).buffer) : buildLine(g)
    const grip=(o.map==='deosai'?7.15:9.65)*(o.weather==='snow'?.43:o.weather==='rain'?.76:1)
    let prev=-100
    for(let i=0;i<n;i++){
      const s=i*t.step,a=(i+n-5)%n,b=(i+5)%n
      const curve=t.curvature[i],abs=Math.abs(curve)
      const k=Math.abs(curve+(line[a]+line[b]-2*line[i])/(5*t.step)**2)
      speed[i]=Math.min(48,Math.sqrt(grip/Math.max(.001,k,abs*.89)))
      if(abs>.006 && s-prev>88 && abs>=Math.abs(t.curvature[a]) && abs>Math.abs(t.curvature[b])){
        const side=curve>0?'right':'left'
        if(!f.hairpins.some(h=>Math.abs(h-s)<70))this.notes.push({s,note:side+'_'+clamp(Math.round(6.9-abs*155),1,6)})
        if(Math.abs(t.curvature[(i+18)%n])>abs*1.35)this.notes.push({s:s+35,note:'tightens'})
        prev=s
      }
    }
    for(let i=n*2-1;i>=0;i--){
      const j=i%n
      speed[j]=Math.min(speed[j],Math.sqrt(speed[(j+1)%n]**2+1.13*grip*t.step))
    }
    for(const s of f.hairpins)this.notes.push({s,note:'hairpin_'+(t.curvatureAt(s)>0?'right':'left')})
    for(const s of f.crests)this.notes.push({s,note:'crest'})
    for(const s of f.bumps)this.notes.push({s,note:'bumps'})
    for(const [list,note] of [[f.fords,'ford'],[f.mud,'mud'],[f.boulders,'rocks'],[f.exposed,'narrow']] as const)
      for(const q of list)this.notes.push({s:q.s0,note})
    this.notes.push({s:t.checkpoints.at(-1)!,note:'last_sector'})
    this.notes.sort((a,b)=>a.s-b.s)
  }
}

export class Driver {
  u:Controls={throttle:0,brake:0,steer:0,drift:false,horn:false,shift:0}
  spot={x:0,y:0,z:0,dx:0,dz:0}
  rocks:Rock[]=[]
  pace:number; lane=0; mistake=0; next=0; random:()=>number; attack=0; cooldown=0; escape=0
  constructor(o:RaceOptions,id:number,rnd:()=>number){
    this.random=rnd
    this.pace=id?({easy:.735,medium:.915,hard:1.002}[o.difficulty]+[0,.026,.016,-.013,-.045,-.064][id]+(rnd()-.5)*.035):.99
  }
  think(b:Body,all:Body[],p:Plan,g:Ground,o:RaceOptions,time:number,contacts:Contacts){
    const t=g.track,u=this.u,v=Math.abs(b.speed)/3.6,hard=o.difficulty==='hard',simple=this.pace===0
    const aggressive=!b.player && o.difficulty!=='easy',hunter=hard && b.id<=2 && !b.player
    const look=clamp(5+v*.62,7,32),s=b.s+look,edge=t.halfWidth-1.45
    const idx=t.index(s),curve=t.curvature[idx]
    let target=simple?0:p.line[idx],pace=this.pace
    if(!b.player && time>this.next){
      this.next=time+6+this.random()*17
      this.mistake=time+this.random()*(hard?.35:aggressive?1:2)
    }
    if(time<this.mistake)pace*=.8
    let nearest=34
    if(!simple)for(const other of all){
      if(other===b || other.finished || other.wrecked)continue
      const d=t.gap(b.s,other.s),side=b.lateral-other.lateral
      if(d< -8 || d>nearest || Math.abs(side)>6)continue
      const sign=Math.sign(side)||((b.id%2)?1:-1)
      if(aggressive && Math.abs(d)<5 && time>this.cooldown && (other.player || this.random()<.1)){
        this.attack=time+(hunter?.8:.52); this.cooldown=time+(hunter?1.15:2.6)
      }
      if(time<this.attack && Math.abs(d)<6 && aggressive){
        target=other.lateral-sign*.85;nearest=d
      }else if(d>=0 && d<13){
        const way=Math.abs(other.lateral+sign*2.25)>edge?-sign:sign
        target=other.lateral+way*2.3; nearest=d
      }else if(d>=13 && Math.abs(side)<4){
        target=other.lateral;nearest=d
      }else if(d<0 && aggressive)target=other.lateral+.3*sign
    }
    t.at(s,target,this.spot)
    const q=this.spot
    for(const rock of g.rocksNear(q.x,q.z,4,this.rocks))if(Math.abs(target)>edge-.8 && rock.r>.5)target*=.5
    const cell=contacts.cells.get(Math.floor(q.x/24)*65536+Math.floor(q.z/24))
    if(cell)for(const r of cell){
      const side=(q.x-r.x)*-q.dz+(q.z-r.z)*q.dx
      if(Math.abs(side)<r.r+1.3 && Math.hypot(q.x-r.x,q.z-r.z)<6)target+=(Math.sign(side)||1)*(r.r+1.5)
    }
    this.lane+=clamp(clamp(target,-edge,edge)-this.lane,-.48,.48)
    t.at(s,this.lane,q)
    const x=q.x-b.px,z=q.z-b.pz,heading=v>2?Math.atan2(b.vx,-b.vz):b.yaw
    const err=Math.atan2(x*Math.cos(heading)+z*Math.sin(heading),x*Math.sin(heading)-z*Math.cos(heading))
    const demand=Math.atan(2*(b.model.axleFront+b.model.axleRear)*Math.sin(clamp(err,-1.55,1.55))/Math.max(4,Math.hypot(x,z)))/lock(v)
    u.steer=clamp(demand,-1,1)
    const optimal=p.speed[t.index(b.s+v*.18)]
    const goal=Math.abs(err)>1?7:optimal*pace*(Math.abs(b.lateral)>t.halfWidth? .81:1)
    u.throttle=simple?1:clamp((goal-v)*.65+.47,0,1)
    u.brake=simple?0:clamp((v-goal-.45)*.48,0,1)
    u.drift=pace>.91 && Math.abs(curve)>.018 && Math.abs(demand)>.45 && v>10 && b.driftTime<2.6
    if(b.stuck>1.1 && time>this.escape+2)this.escape=time+1.45
    if(time<this.escape){u.brake=1;u.throttle=0;u.steer=-Math.sign(u.steer);u.drift=false}
    if(b.gear<0 && (time>=this.escape || b.speed< -15)){u.throttle=1;u.brake=0}
    b.power=1+(!b.player && hard?tune.hardPower:0)+(!b.player?clamp((all[0].progress-b.progress)/180,0,1)*tune.catchUp:0)
    b.grip=1+(!b.player && hard?tune.hardGrip:0)
    return u
  }
}
