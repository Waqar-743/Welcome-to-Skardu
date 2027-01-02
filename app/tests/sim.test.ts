import assert from 'node:assert/strict'
import { nodeGround } from './node.ts'
import { Body } from '../src/sim/body.ts'
import { CARS,CAR_IDS } from '../src/sim/specs.ts'
import { Contacts } from '../src/sim/collision.ts'
import { RaceSim } from '../src/sim/index.ts'
import { drive } from '../src/sim/physics.ts'
import type { Controls,SimEvent,Surface,Weather } from '../src/core/types.ts'
const g=await nodeGround('sarfaranga')
let surface:Surface='asphalt',weather:Weather='clear'
g.height=()=>0
g.waterLevel=()=>surface==='water'?.35:-1000
g.surface=()=>surface
const events:SimEvent[]=[]
let b=new Body(CARS.jeep,0,'test')
function run(sec:number,gas=1,steer=0,drift=false,brake=0){
  const u:Controls={throttle:gas,steer,drift,brake,horn:false,shift:0}
  for(let j=0;j<Math.round(sec*120);j++)drive(b,u,g,weather,false,events)
}
function reset(v=0){
  b=new Body(b.model,0,'test');b.px=4000;b.pz=-4000;b.vz=-v;b.speed=v*3.6
  events.length=0;surface='asphalt';weather='clear'
}
for(const id of CAR_IDS){
  b=new Body(CARS[id],0,'test');reset()
  let n=0
  while(b.speed<100 && n++<1200)run(1/120)
  run(36)
  const top=b.speed
  reset(100/3.6)
  for(let i=0;b.speed>.1 && i<600;i++)run(1/120,0,0,false,1)
  const stop=-4000-b.pz
  reset(25);run(2,1,1)
  const skid=b.yaw
  assert(!b.drifting && Math.abs(b.driftAngle)<.16)
  reset(35);run(.24,1,1);run(.24,1,-1);run(.4)
  const lane=b.px-4000
  reset(26);run(.6,1,1,true)
  const angle=b.driftAngle*57.296
  run(.2,.2,1,true);run(.65,1,-1,true)
  const flick=b.driftAngle*57.296
  assert(b.wheels[2].slip>.8 && b.boost>.1)
  run(.55)
  const exit=b.driftAngle*57.296
  assert(!b.drifting && events.some(e=>e.type==='drift') && b.boost>0)
  reset();run(3,1,1,true)
  const donut=b.yaw
  reset(25);b.py=5;b.vy=2;run(2)
  const land=b.health
  assert(events.some(e=>e.type==='land' && e.air>.6) && land<100 && land>60)
  reset();b.hurt(32,1,0);run(1,0);assert(Math.abs(b.roll)>3);run(1.1,0)
  const roll=b.roll
  const speeds:number[]=[]
  for(const s of ['asphalt','sand','mud','water','gravel','rock','grass'] as const){
    reset(32);surface=s;run(2);speeds.push(b.speed)
    if(s==='water')assert(events.some(e=>e.type==='splash') && b.wet>0)
  }
  for(const w of ['clear','rain','snow'] as const){
    reset(28);weather=w;run(1,0,0,false,1);speeds.push(b.speed)
  }
  assert(n/120>4.8 && n/120<6 && top>166 && stop>39 && stop<45)
  assert(skid>.55 && lane>1 && lane<4 && Math.abs(roll)<.01)
  assert(angle>25 && angle<46 && flick< -23 && Math.abs(exit)<3 && donut>6)
  assert(speeds.slice(1,7).every(v=>v<speeds[0]) && speeds[7]<speeds[8] && speeds[8]<speeds[9])
  reset(25);run(1,1,1,true)
  const driftSpeed=b.speed,driftTurn=Math.atan2(b.vx,-b.vz)
  reset(25);run(1,0,1,false,1)
  assert(driftSpeed>b.speed && driftTurn>Math.atan2(b.vx,-b.vz))
  reset(25);run(1,0,0,true)
  assert(!b.drifting && Math.abs(b.yaw)<.001 && b.speed<80)
  reset(20);run(1,1,1,true);run(.05,1,0,false);run(.8,1,-1,true)
  assert(b.drifting && b.driftAngle<-.4)
  reset();run(2,0,0,false,1);assert(b.gear===-1 && b.speed< -10)
  console.log(id,[n/120,top,stop,skid,lane,angle,flick,exit,donut,land,roll,...speeds].map(x=>x.toFixed(2)).join(' '))
}

// A full-speed strike against a narrow post must not pass through it.
b=new Body(CARS.jeep,0,'test')
reset(45);run(22)
const solo=b.speed
reset(45);b.draft=1;run(22)
assert(b.speed>solo && b.speed<solo*1.095, [solo,b.speed].join(' / '))
console.log('Jeep at sustained full draft',solo.toFixed(1),b.speed.toFixed(1))
const hits=new Contacts()
reset(200/3.6)
hits.set([{x:4000,z:-4005,r:.08}])
for(let i=0;i<20;i++){run(1/120);hits.resolve(g,[b],events)}
assert(b.pz> -4005 && b.health>=68 && b.health<100 && events.some(e=>e.type==='hit'))
const heavy=new Body(CARS.wagon,0,'heavy'),light=new Body(CARS.compact,1,'light')
heavy.px=light.px=4000;heavy.pz=-4000;light.pz=-4004;light.px+=.7;heavy.vz=-20
hits.resolve(g,[heavy,light],events)
assert(Math.abs(light.vz)>Math.abs(heavy.vz+20) && Math.abs(light.crashYaw)>0)
assert(Math.abs(heavy.vz*heavy.model.mass+light.vz*light.model.mass+20*heavy.model.mass)<.01)

const map=await nodeGround('sarfaranga')
const opts={map:map.id,car:'jeep',rivals:5,weather:'clear',hour:'noon',laps:1,seed:123,difficulty:'hard'} as const
const idle:Controls={throttle:0,steer:0,brake:0,horn:false,shift:0,drift:false}
function sample(draw:boolean){
  const race=new RaceSim(map,opts)
  race.startCountdown()
  for(let i=0;i<360;i++)race.step(idle)
  assert.deepEqual(race.drainEvents().filter(e=>e.type==='count').map(e=>e.value),[3,2,1,0])
  race.setAutopilot(true)
  for(let i=0;i<1800;i++){
    race.step(idle)
    if(draw && i%2===0)race.interpolate(.3)
  }
  return race
}
const a=sample(true),other=sample(false)
assert.deepEqual(a.results(),other.results())
assert.deepEqual(a.ghostData(),other.ghostData())
const initial=other.cars[0].px
a.replay.seek(0);assert(Math.abs(a.cars[0].px-initial)>1)
a.replay.seek(15);assert(Math.abs(a.cars[0].px-initial)<.06)
assert(a.replay.duration===15 && a.replay.bytes===8+301*6*14)
const trial=new RaceSim(map,{...opts,rivals:0})
trial.setGhost(a.ghostData());assert(trial.ghost)
trial.startCountdown()
for(let i=0;i<360;i++)trial.step({...idle,throttle:1})
assert.equal(trial.race.penalty,2)
trial.resetPlayer();assert.equal(trial.race.penalty,4)
trial.setManual(true);trial.step({...idle,shift:1});assert.equal(trial.cars[0].gear,2)
const player=trial.cars[0]
player.health=0;trial.step(idle);assert(trial.race.slowMotion<1 && player.wrecked)
for(let i=0;i<362;i++)trial.step(idle)
assert.equal(player.health,25);assert(!player.wrecked)
player.health=0;trial.step(idle);assert.equal(trial.race.phase,'wrecked')
console.log('Post, mass, spin, determinism, replay, ghost, countdown, reset, manual shift and wreck checks passed.')

a.step(idle);other.step(idle)
assert.deepEqual(a.results(),other.results())
for(const [i,c] of a.cars.entries())assert.equal(c.pz,other.cars[i].pz)

const rules=new RaceSim(map,{...opts,rivals:0})
rules.startCountdown()
for(let i=0;i<360;i++)rules.step(idle)
const driver=rules.cars[0] as Body
function place(s:number,right=0){
  const p=map.track.at(s,right)
  driver.px=p.x;driver.pz=p.z;driver.py=map.height(p.x,p.z)
  rules.step(idle)
}
for(let s=10;s<180;s+=12)place(s,15)
assert(rules.drainEvents().some(e=>e.type==='warning' && e.kind==='shortcut'))
for(let s=0;s<=520;s+=10)place(s)
assert.equal(driver.checkpoint,1)
const location=map.track.at(driver.s)
driver.vx=-location.dx*10;driver.vz=-location.dz*10
rules.step(idle)
assert(rules.race.wrongWay)
driver.px=0;rules.step(idle)
assert(rules.drainEvents().some(e=>e.type==='warning' && e.kind==='edge'))
console.log('Live resume, shortcut, checkpoint, wrong-way and edge checks passed.')
