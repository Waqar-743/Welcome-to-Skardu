import { clamp, type Controls, type SimEvent, type Weather } from '../core/types.ts'
import type { Ground } from '../map/ground.ts'
import type { Body } from './body.ts'
import { dt, tune as k, tyre } from './tuning.ts'

export function lock(v:number){return k.lock/(1+k.fade*v*v)}
function gearbox(b:Body,u:Controls,v:number,manual:boolean,events:SimEvent[]){
  b.shiftTime=Math.max(0,b.shiftTime-dt)
  b.reverseTime=u.brake>.6 && v<.45 && !u.throttle?b.reverseTime+dt:0
  let gear=b.gear
  if(manual) gear=clamp(gear+u.shift,-1,5)
  else if(b.reverseTime>.35) gear=-1
  else if(gear<1){if(u.throttle && b.speed>-2 || gear===0) gear=1}
  else if(v*3.6>k.gears[gear]*.935 && gear<5) gear++
  else if(gear>1 && v*3.6<k.gears[gear-1]*.78) gear--
  if(gear!==b.gear && !b.shiftTime){
    b.gear=gear; b.shiftTime=k.gap; events.push({type:'gear',car:b.id,gear})
  }
  b.shifting=b.shiftTime>0
  const reverse=b.gear<0 && !manual
  b.throttle=reverse?u.brake:u.throttle; b.brake=reverse?u.throttle:u.brake; b.horn=u.horn
  const limit=k.gears[b.gear]||36
  const rpm=Math.max(950+b.throttle*(b.gear?k.clutch-950:5900),v*3.6/limit*b.redline)
  b.rpm+=(Math.min(b.redline,rpm)-b.rpm)*dt*19
  if(!b.gear || b.shifting || v*3.6>limit*1.03) return 0
  const torque=1-k.torqueDrop*(b.rpm/b.redline-k.peakRpm)**2
  return Math.sign(b.gear)*b.throttle*torque*k.torque*(58/limit)**.91*(b.model.power/b.model.mass/.137)**.65
}

// Spring compression and damping come from the vertical velocity at each corner.
function suspension(b:Body,g:Ground,events:SimEvent[]){
  const m=b.model,s=Math.sin(b.yaw),c=Math.cos(b.yaw),n=b.normal
  let lift=0, pitch=0,roll=0,wet=false,minY=-Infinity,slope=0
  const t=g.track,i=t.index(b.s),dx=t.dx[i],dz=t.dz[i]
  for(let j=0;j<4;j++){
    const w=b.wheels[j],a=j<2?m.axleFront:-m.axleRear,h=(j%2?1:-1)*m.trackHalf
    w.x=b.px+s*a+c*h; w.z=b.pz-c*a+s*h
    const floor=g.height(w.x,w.z),base=b.py+b.pitch*a+(b.tipped?0:b.roll*h)
    const d=base-floor
    minY=Math.max(minY,floor-(base-b.py)-.28)
    w.drop=clamp(d,-.28,k.travel); w.contact=d<=k.travel
    w.y=w.contact?floor:base-k.travel
    const x=w.x-b.px,z=w.z-b.pz
    w.surface=g.surface(w.x,w.z,t.wrap(b.s+x*dx+z*dz),b.lateral-x*dz+z*dx)
    w.water=Math.max(0,g.waterLevel(w.x,w.z)-floor)
    if(w.water>.04 && w.contact)wet=true
    if(!w.contact){w.load=0;continue}
    g.normal(w.x,w.z,n)
    const groundVy=-(n.x*b.vx+n.z*b.vz)/Math.max(.4,n.y)
    const rate=clamp(b.vy+b.pitchRate*a+(b.tipped?0:b.rollRate*h)-groundVy,-12,12)
    const force=9.81-d*k.spring*(1+4*Math.abs(d))-Math.min(0,d+.15)*420-rate*(rate<0?k.bump:k.rebound)
    w.load=clamp(force/9.81,0,6)
    slope+=groundVy*.25
  }
  for(let j=0;j<4;j++){
    const w=b.wheels[j],other=b.wheels[j^1],a=j<2?m.axleFront:-m.axleRear,h=(j%2?1:-1)*m.trackHalf
    if(w.contact && other.contact) w.load=clamp(w.load+(other.drop-w.drop)*k.bar/9.81,0,6)
    const f=w.load*2.4525
    lift+=f; pitch+=f*a; roll+=f*h
  }
  if(wet && !b.submerged) events.push({type:'splash',car:b.id,strength:Math.abs(b.speed)/3.6})
  b.submerged=wet; b.wet=wet?k.dry:Math.max(0,b.wet-dt)
  if(lift<.1){
    b.airTime+=dt; b.airborne=b.airTime>.065
    b.pitchRate+=dt*(b.throttle-b.brake)*k.trim
  }else{
    if(b.airTime>.11){
      const impact=Math.max(0,slope-b.vy)+Math.abs(b.roll)*5+Math.abs(b.pitch-Math.atan2(slope,Math.abs(b.speed)/3.6+1))*6
      events.push({type:'land',car:b.id,air:b.airTime,strength:impact})
      if(impact>k.badLanding){
        const loss=clamp((impact-k.badLanding)*.035,0,.5)
        b.vx*=1-loss; b.vz*=1-loss; b.hurt(3+loss*45,0,0)
      }
    }
    b.airTime=0; b.airborne=false
    b.pitchRate+=(pitch+b.az*.46)*m.mass/b.inertia[0]*dt
    if(!b.tipped)b.rollRate+=(roll+b.ax*.39)*m.mass/b.inertia[2]*dt
  }
  b.vy+=dt*(lift-9.81); b.py+=b.vy*dt
  if(b.py<minY){b.py=minY;b.vy=Math.max(b.vy,slope-1)}
  b.pitch=clamp(b.pitch+clamp(b.pitchRate,-3,3)*dt,-.85,.85)
  if(b.tipped){
    b.tipped=Math.max(0,b.tipped-dt)
    b.roll=Math.sign(b.rollRate)*Math.PI*Math.min(1,(2-b.tipped)*2,b.tipped*2)
    if(!b.tipped)b.rollRate=0
  }else b.roll=clamp(b.roll+clamp(b.rollRate,-4,4)*dt,-.65,.65)
}

function slide(b:Body,u:Controls,v:number,events:SimEvent[]){
  const dir=Math.abs(u.steer)>.12?Math.sign(u.steer):0
  if(!u.drift)b.spinning=0
  if(u.drift && dir && !b.spinning && !b.tipped && b.gear>0 && (v>5 || b.throttle>.55)){
    if(!b.drifting){b.energy=b.burst=b.boost=b.driftTime=0}
    b.drifting=true; b.side=dir; b.driftTime+=dt
    if(v>7 && b.driftTime>k.hold)b.spinning=1
  }else if(b.drifting){
    b.drifting=false
    const score=Math.floor(b.energy*1000)
    if(score>85 && !b.spinning){
      b.driftScore+=score; b.boost=Math.min(1,b.energy); b.burst=k.minBurst+k.extraBurst*b.boost
      if(b.player)events.push({type:'drift',score,time:b.driftTime,grade:score>750?'perfect':score>390?'great':'good'})
    }
    b.driftTime=0
  }
}

export function drive(b:Body,u:Controls,g:Ground,weather:Weather,manual:boolean,events:SimEvent[]){
  const m=b.model,v=Math.sqrt(b.vx*b.vx+b.vz*b.vz),s=Math.sin(b.yaw),c=Math.cos(b.yaw)
  const forward=b.vx*s-b.vz*c,back=forward<-.1?-1:1
  const rate=Math.abs(u.steer)<Math.abs(b.steer)?k.returnRate:k.ramp/(1+.017*v)
  b.steer+=clamp(u.steer-b.steer,-rate*dt,rate*dt)
  const motor=gearbox(b,u,v,manual,events)
  suspension(b,g,events)
  slide(b,u,v,events)
  const donut=u.drift && !!u.steer && b.throttle>.55 && v<6 && b.driftTime>0
  const hand=u.drift && !b.drifting
  const steer=b.steer+(k.pull*(b.damage[3]-b.damage[2]))
  const angle=steer*lock(v), wheelbase=m.axleFront+m.axleRear
  const slideAngle=back>0 && v>.3?Math.atan2(-(b.vx*c+b.vz*s),forward):0
  const dir=v>.05?Math.atan2(b.vx,-b.vz):b.yaw
  const target=b.drifting?b.side*(k.angle+.18*(Math.abs(u.steer)-.7)+.16*(b.throttle-.7)):0
  const kick=k.kick*clamp(.85+v*.007-b.az*.012,.78,1.22)
  const assist=clamp((target-slideAngle)*(b.drifting?5:k.catch),-kick,kick)*(weather==='snow'?.69:1)
  const lateral=b.drifting?b.side*(11+4*Math.abs(steer)):v*v*Math.tan(angle)/wheelbase
  const max=(m.top+2)/3.6*(1+k.draft*b.draft)-.52*b.draft // drag relief already buys part of the speed gain
  const power=motor*b.power*g.track.file.power_scale*(1-k.powerLoss*(1-Math.min(1,b.health/k.smokeHealth)))*clamp((max-v)*.4+.69,0,1)
  let accel=0,turn=0,drag=0,contacts=0,sand=false
  for(let j=0;j<4;j++){
    const w=b.wheels[j],rear=j>1,tab=tyre[w.surface]
    w.steer=rear?0:-angle+(b.drifting?slideAngle*.56:0)
    const load=Math.min(2.4,w.load),mu=tab[0]*(weather==='clear'?1:weather==='rain'?tab[3]:tab[4])
    const peak=9.81*mu*m.grip*.01*b.grip*(1-.035*b.wet)*load*(1-k.loadFall*(load-1))
    const driveForce=power*2*(rear?k.rear:1-k.rear)
    const brake=b.brake*k.abs*peak+(rear && hand?peak:0)
    const longitudinal=driveForce*back-brake
    const slip=Math.abs(longitudinal)/Math.max(.1,peak)
    const latSlip=Math.abs(lateral)/Math.max(1,peak)
    const sliding=Math.max(0,latSlip-1,slip-1)
    const fall=tab[1]*(weather==='snow'?.78:weather==='rain'?.94:1)
    const grip=peak*(1-(1-fall)*Math.min(1,sliding*.16))
    const spin=Math.max(0,slip-1)*(1-k.traction)
    w.slip=clamp(Math.max(spin,latSlip*.25,(rear && u.drift)?1:Math.abs(slideAngle)),0,1)
    w.spin+=dt/m.wheelRadius*(rear && hand?0:forward+Math.sign(motor)*(spin*5+(rear && b.drifting?11:0)))
    if(!w.contact)continue
    contacts++
    const sandy=w.surface==='sand'
    sand ||= sandy
    // Reserve cornering force under throttle. ABS reserves some steering under braking.
    const y=clamp(lateral,-grip,grip)*(brake>.1?.68:1)*(b.drifting?1:1-.07*b.throttle*Math.min(1,latSlip))
    const x=Math.sqrt(Math.max(0,grip*grip-y*y))
    accel+=clamp(longitudinal,-x,x)*.25
    turn+=y*.25*(sandy?1+k.berm*b.sink:1)*(b.drifting?1.18:1)
    drag+=.25*(tab[2]+(sandy?k.sink*b.sink*v*v:0)+k.ford*Math.min(1,w.water)*v*v)
  }
  b.sink=clamp(b.sink+dt*(sand?2:-1),0,1)
  const contact=contacts*.25
  if(b.burst>0 && contact){
    accel+=k.push*(.5+.5*b.boost)*contact
    b.boost*=Math.max(0,1-dt/b.burst); b.burst=Math.max(0,b.burst-dt)
  }
  if(b.drifting && !donut && v>7 && contact){
    b.energy+=Math.abs(slideAngle)*v*dt*k.charge
    b.boost=Math.min(1,b.energy)
  }
  if(b.spinning || b.tipped){accel=-8*contact;turn*=.2}
  if(donut){accel=(3-v)*5*contact;turn=v*k.donut*b.side}
  const slope=clamp(b.pitch,-.5,.5)*9.81*contact
  accel-=drag+k.aero*v*v*(1-b.draft*.32)+contact*((1-b.throttle)*(1-b.brake)*k.engineBrake+back*slope)
  if(v<.1 && motor)accel=Math.abs(motor)*contact-drag
  if(v<.1 && !motor)accel=Math.min(0,accel)
  const speed=Math.max(0,v+dt*accel)
  const travelRate=turn/Math.max(v,2)
  b.crashYaw*=1-3*dt
  const yawTarget=travelRate*back+assist+b.crashYaw+(b.spinning?b.side*k.spin:0)
  b.yawRate+=(yawTarget-b.yawRate)*dt*contact*(b.drifting?16:23)
  b.yaw+=b.yawRate*dt
  const travel=(v<.1?b.yaw+(motor<0?Math.PI:0):dir)+travelRate*dt
  b.vx=Math.sin(travel)*speed; b.vz=-Math.cos(travel)*speed
  b.px+=b.vx*dt; b.pz+=b.vz*dt; b.speed=speed*3.6*back
  b.driftAngle=slideAngle; b.ax=turn; b.az=accel*back
  b.pose()
}
