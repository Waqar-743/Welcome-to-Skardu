import type { Context } from '../core/context.ts'
import { clamp, type CameraMode, type CarId, type CarState } from '../core/types.ts'
import { RaceSim } from '../sim/index.ts'
import { CARS } from '../sim/specs.ts'
import { Body } from '../sim/body.ts'
import { Effects } from '../fx/index.ts'
import { CarsView, CarCamera } from './index.ts'

export async function run(ctx:Context,engine?:{focus:{set(x:number,y:number,z:number):void}}){
  const query=new URLSearchParams(location.search)
  const car=(query.get('car') || 'jeep') as CarId
  const mode=query.get('mode') || (query.get('dev')==='fx'?'chase':'orbit')
  const sim=new RaceSim(ctx.ground,{car,map:ctx.map,hour:ctx.hour,weather:ctx.weather,rivals:clamp(Number(query.get('rivals')),0,5),difficulty:'medium',laps:1})
  const cars=sim.cars, player=cars[0]
  const view=await CarsView.create(ctx,cars)
  const fx=await Effects.create(ctx,cars)
  const camera=new CarCamera(ctx)
  if(query.has('lod'))view.forceLod=clamp(Number(query.get('lod')),0,2)
  const scripted=query.has('at') || query.has('speed')
  const speed=Number(query.get('speed')??0)/3.6
  let at=Number(query.get('at')??0),time=0,acc=0
  const lateral=Number(query.get('off')??0)
  function position(c:CarState,s:number,dt:number){
    const body=c as Body
    body.put(ctx.ground,s,lateral+(c.id?c.id%2?2.1:-2.1:0))
    c.speed=speed*3.6;c.rpm=1300+Math.abs(speed)*113
    c.vx=Math.sin(body.yaw)*speed;c.vz=-Math.cos(body.yaw)*speed
    for(const w of c.wheels){
      w.spin+=speed*dt/CARS[c.spec].wheelRadius
      w.slip=Number(query.get('slip')??.1)
      w.water=Math.max(0,ctx.ground.waterLevel(w.x,w.z)-w.y)
    }
  }
  if(query.has('damage')){player.damage[0]=player.damage[2]=.81;player.health=32}
  if(!scripted && mode!=='orbit'){sim.startCountdown();sim.setAutopilot(true)}
  function update(dt:number){
    time+=dt
    if(scripted){
      at+=speed*dt
      for(const c of cars)position(c,at+c.id*5,dt)
    }else if(mode!=='orbit'){
      acc+=dt
      while(acc>=1/120){sim.step(input);acc-=1/120}
      sim.interpolate(acc*120)
      for(const e of sim.drainEvents())fx.event(e)
    }
    if(mode==='orbit')camera.orbit(query.has('angle')?(Number(query.get('angle'))*Math.PI/180-2.42)/.19:time,player)
    else if(mode==='replay')camera.replay(time,player,dt)
    else {camera.mode=mode as CameraMode;camera.update(dt,player,query.has('back'))}
    engine?.focus.set(player.px,player.py,player.pz)
    view.update(dt,camera.mode)
    fx.update(dt)
  }
  const input={throttle:0,steer:0,brake:0,shift:0 as const,horn:false,drift:false}
  update(0)
  return {update,dispose(){view.dispose();fx.dispose()}}
}

