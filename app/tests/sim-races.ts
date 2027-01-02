import { nodeGround } from './node.ts'
import { RaceSim } from '../src/sim/index.ts'
import type { Difficulty,MapId } from '../src/core/types.ts'
const idle={throttle:0,brake:0,steer:0,drift:false,shift:0 as const,horn:false}
const [map='sarfaranga',difficulty='hard',seed='1',pace='.99',verbose='']=process.argv.slice(2)
const g=await nodeGround(map as MapId)
for(const level of difficulty.split(','))for(const skill of pace.split(','))for(const key of seed.split(',')){
  const start=performance.now()
  const sim=new RaceSim(g,{map:g.id,car:'jeep',rivals:5,weather:'clear',hour:'noon',laps:verbose==='five'?5:1,seed:+key,difficulty:level as Difficulty})
  const plan=performance.now()-start
  sim.setAutopilot(true,+skill);sim.startCountdown()
  let hits=0,resets=0,drifts=0,top=0,off=0
  const begin=performance.now()
  for(let i=0;i<120*(verbose==='five'?1750:420);i++){
    sim.step(idle)
    const b=sim.cars[0]
    if(verbose==='verbose' && i%1200===0)console.log(i/120,sim.cars.map(c=>[c.progress,c.speed,c.lateral,c.health].map(Math.round).join('/')).join(' '))
    if(i%2===0)sim.interpolate(.6)
    if(sim.race.offRoute)off++
    top=Math.max(top,b.speed)
    for(const e of sim.drainEvents()){
      if(e.type==='hit' && e.car===0 && e.other!==-1)hits++
      if(e.type==='reset')resets++
      if(e.type==='drift')drifts++
    }
    if(sim.race.phase==='finished'||sim.race.phase==='wrecked')break
  }
  const t=sim.race.time
  console.log([map,level,key,skill,sim.race.phase,sim.results().find(a=>a.player)!.rank,t.toFixed(2),sim.race.phase==='finished'?(3.6*g.track.length*sim.race.laps/t).toFixed(1):'DNF',hits,resets,drifts,top.toFixed(1),(off/120).toFixed(1),plan.toFixed(1),((performance.now()-begin)/(120*t)).toFixed(4),sim.replay.bytes].join(' '))
}
