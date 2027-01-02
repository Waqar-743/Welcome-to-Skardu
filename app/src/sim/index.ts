import { clamp, random, type CarState, type Controls, type RaceOptions, type RaceState, type ResultRow, type SimEvent } from '../core/types.ts'
import type { Ground } from '../map/ground.ts'
import { CARS, CAR_IDS } from './specs.ts'
import { Body } from './body.ts'
import { drive } from './physics.ts'
import { dt, tune } from './tuning.ts'
import { Contacts, type Solid } from './collision.ts'
import { Driver, Plan, names } from './planner.ts'
import { Frame, Replay } from './replay.ts'
export { Replay }
export type { Solid }

function compare(a:Body,b:Body){
  if(a.finish || b.finish)return (a.finish||Infinity)-(b.finish||Infinity)
  return Number(a.wrecks>1)-Number(b.wrecks>1) || b.progress-a.progress
}
export class RaceSim {
  readonly cars:CarState[]
  readonly race:RaceState
  readonly replay:Replay
  private bodies:Body[]=[]
  private order:Body[]=[]
  private ground:Ground
  private options:RaceOptions
  private contacts=new Contacts()
  private events:SimEvent[]=[]
  private plan:Plan
  private drivers:Driver[]=[]
  private previous:Frame[]=[]
  private current:Frame[]=[]
  private drawn=false
  private manual=false
  private auto=false
  private falseStart=false
  private tick=0
  private note=0
  private lastNote=-10
  private bestSplits:number[]=[]
  private ghostTrack:ReturnType<typeof Replay.ghost>=null
  constructor(g:Ground,o:RaceOptions){
    this.options=o;this.ground=g
    this.plan=new Plan(g,o)
    const rnd=random(o.seed??4723),slot=Math.min(3,o.rivals)
    for(let i=0;i<=o.rivals;i++){
      const id=CAR_IDS[(CAR_IDS.indexOf(o.car)+i)%CAR_IDS.length]
      const b=new Body(CARS[id],i,names[i]),j=i===0?slot:i<=slot?i-1:i
      b.rank=j+1
      b.put(g,-4-Math.floor(j/2)*7-(j%2)*1.7,o.rivals?(j%2?1.42:-1.42):0)
      this.bodies.push(b);this.order.push(b);this.drivers.push(new Driver(o,i,rnd))
      this.previous.push(new Frame());this.current.push(new Frame())
      this.previous[i].save(b);this.current[i].save(b)
    }
    this.cars=this.bodies;this.replay=new Replay(this.bodies)
    this.race={phase:'grid',countdown:3,time:0,lap:1,laps:o.laps,checkpoint:0,checkpoints:g.track.checkpoints.length,rank:slot+1,cars:o.rivals+1,lapTime:0,bestLap:0,lastLap:0,splits:[],penalty:0,wrongWay:false,offRoute:false,slowMotion:1}
  }
  startCountdown(){
    if(this.race.phase!=='grid')return
    this.race.phase='countdown';this.events.push({type:'count',value:3})
  }
  setSolids(list:Solid[]){this.contacts.set(list)}
  setManual(on:boolean){this.manual=on}
  setAutopilot(on:boolean,pace=.99){this.auto=on;this.drivers[0].pace=pace}
  setGhost(data:ArrayBuffer|null){this.ghostTrack=Replay.ghost(data);this.ghostTrack?.replay.seek(0)}
  get ghost():CarState|null{return this.ghostTrack?.car??null}
  ghostData(){return this.replay.exportGhost()}
  drainEvents(){const list=this.events;if(list.length)this.events=[];return list}
  interpolate(alpha:number){
    for(const b of this.bodies)this.previous[b.id].draw(b,this.current[b.id],clamp(alpha,0,1))
    this.drawn=true
  }
  private recover(b:Body,cost:number){
    b.put(this.ground,b.lastValid)
    b.penalty+=cost
    if(b.player)this.race.penalty=b.penalty
    this.events.push({type:'reset',car:b.id})
    this.previous[b.id].save(b);this.current[b.id].save(b)
  }
  resetPlayer(){
    this.replay.resume()
    if(this.race.phase==='run' && !this.bodies[0].wrecked)this.recover(this.bodies[0],tune.reset)
  }
  private route(b:Body){
    const g=this.ground,t=g.track,r=this.race
    if(!g.inside(b.px,b.pz,4)){
      if(b.player)this.events.push({type:'warning',kind:'edge'})
      this.recover(b,tune.reset);return
    }
    const q=t.locate(b.px,b.pz,b.s,b.place),delta=t.gap(b.s,q.s)
    b.progress+=delta;b.s=q.s;b.lateral=q.lateral
    const off=q.distance>t.halfWidth+3,base=(b.lap-1)*t.length
    if(b.player){
      const i=t.index(b.s),wrong=b.vx*t.dx[i]+b.vz*t.dz[i]<-3
      if(wrong && !r.wrongWay)this.events.push({type:'warning',kind:'wrong_way'})
      r.wrongWay=wrong;r.offRoute=off
    }
    if(b.progress-b.lastValid>tune.shortcut || q.distance>105){
      if(b.player)this.events.push({type:'warning',kind:'shortcut'})
      this.recover(b,3);return
    }
    if(!off)b.lastValid=b.progress
    b.stuck=Math.abs(b.speed)<4?b.stuck+dt:0
    if(!b.player && b.stuck>5 && Math.hypot(b.px-this.bodies[0].px,b.pz-this.bodies[0].pz)>160)this.recover(b,2)
    const next=t.checkpoints[b.checkpoint+1]??t.length,elapsed=r.time-b.lapStart
    if(b.progress<base+next)return
    if(off){
      if(b.player && b.progress-delta<base+next)this.events.push({type:'warning',kind:'missed'})
      return
    }
    if(next<t.length){
      const index=++b.checkpoint,best=this.bestSplits[index-1]
      this.events.push({type:'checkpoint',car:b.id,index,time:elapsed,delta:b.player && best!==undefined?elapsed-best:null})
      if(b.player)r.splits.push(elapsed)
      return
    }
    const best=!b.best || elapsed<b.best
    if(best)b.best=elapsed
    this.events.push({type:'lap',car:b.id,lap:b.lap,time:elapsed,best})
    if(b.player){
      r.lastLap=elapsed;r.bestLap=b.best
      if(best)this.bestSplits=r.splits.slice()
    }
    if(b.lap===r.laps){b.finished=true;b.finish=r.time+b.penalty}
    else{
      b.lap++;b.checkpoint=0;b.lapStart=r.time
      if(b.player){r.splits=[];this.note=0}
    }
  }
  private callNotes(b:Body){
    const r=this.race,t=this.ground.track
    while(this.note<this.plan.notes.length){
      const q=this.plan.notes[this.note],gap=q.s+(b.lap-1)*t.length-b.progress
      if(gap>clamp(b.speed*.73,35,145))break
      this.note++
      if(q.note==='last_sector' && b.lap!==r.laps)continue
      if(gap>0 && (r.time-this.lastNote>1.3 || !q.note.includes('_') || q.note.startsWith('hairpin'))){
        this.events.push({type:'note',note:q.note});this.lastNote=r.time
      }
    }
  }
  step(input:Controls){
    const r=this.race,g=this.ground,o=this.options,p=this.bodies[0]
    if(r.phase==='countdown'){
      if(!this.auto && input.throttle>.25 && !this.falseStart && this.tick<336){
        this.falseStart=true;r.penalty=p.penalty=2;this.events.push({type:'warning',kind:'false_start'})
      }
      r.countdown=3-++this.tick/120
      if(this.tick%120===0)this.events.push({type:'count',value:r.countdown as 0|1|2})
      if(this.tick===360){r.phase='run';this.tick=0;this.replay.record()}
      return
    }
    if(r.phase!=='run')return
    this.replay.resume()
    r.time=++this.tick/120
    for(const b of this.bodies){
      if(this.drawn)this.current[b.id].draw(b,this.current[b.id],1)
      this.previous[b.id].save(b)
    }
    this.drawn=false
    for(const b of this.bodies){
      if(b.finished)continue
      if(b.wrecked){
        if(b.wrecks===1 && r.time-b.wreckTime>=3){
          b.wrecked=false;b.health=25;this.recover(b,0)
          if(b.player)r.slowMotion=1
        }
        continue
      }
      b.draft=0
      for(const a of this.bodies)if(a!==b && !a.finished && !a.wrecked){
        const gap=g.track.gap(b.s,a.s)
        if(gap>3 && gap<32)b.draft=Math.max(b.draft,Math.min(1,(32-gap)/17)*(1-Math.abs(a.lateral-b.lateral)/2.8))
      }
      let control=input
      if(!b.player || this.auto){
        const d=this.drivers[b.id]
        if(this.tick===1 || (this.tick+b.id)%4===0)d.think(b,this.bodies,this.plan,g,o,r.time,this.contacts)
        control=d.u
      }
      drive(b,control,g,o.weather,b.player && this.manual && !this.auto,this.events)
    }
    this.contacts.resolve(g,this.bodies,this.events)
    for(const b of this.bodies){
      if(!b.finished && !b.wrecked){
        if(!b.health){
          b.wrecked=true;b.wrecks++;b.wreckTime=r.time
          this.events.push({type:'wreck',car:b.id})
          if(b.player){if(b.wrecks>1)r.phase='wrecked';else r.slowMotion=.4}
        }else this.route(b)
      }
      this.current[b.id].save(b)
    }
    this.order.sort(compare)
    for(let i=0;i<this.order.length;i++){
      const b=this.order[i]
      b.rank=i+1
      if(b.finished && b.finish===r.time+b.penalty)this.events.push({type:'finish',car:b.id,rank:b.rank,time:b.finish})
    }
    if(p.rank!==r.rank)this.events.push({type:'rank',from:r.rank,to:p.rank})
    r.rank=p.rank;r.penalty=p.penalty;r.lap=p.lap;r.checkpoint=p.checkpoint;r.lapTime=r.time-p.lapStart
    if(p.finished)r.phase='finished'
    this.callNotes(p)
    if(this.tick%6===0)this.replay.record()
    this.ghostTrack?.replay.seek(r.time)
  }
  results():ResultRow[]{
    const r=this.race,total=r.laps*this.ground.track.length
    const rows=this.bodies.map(b=>({rank:b.rank,name:b.name,car:b.spec,player:b.player,
      time:b.finish||r.time+(total-b.progress)/Math.max(8,b.progress/Math.max(.1,r.time))+b.penalty,
      estimated:!b.finished,bestLap:b.best,penalty:b.penalty,wrecked:b.wrecks>1}))
    rows.sort((a,b)=>Number(a.wrecked)-Number(b.wrecked)||a.time-b.time)
    rows.forEach((row,i)=>row.rank=i+1)
    return rows
  }
}
