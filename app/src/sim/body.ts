import { clamp, type CarState, type CarSpec, type WheelState } from '../core/types.ts'
import type { Ground } from '../map/ground.ts'
import { tune } from './tuning.ts'
function wheel():WheelState {
  return {x:0,y:0,z:0,drop:0,steer:0,spin:0,load:1,slip:0,contact:true,surface:'asphalt',water:0}
}
export class Body implements CarState {
  id:number; spec:CarSpec['id']; model:CarSpec; name:string; number:number; player:boolean
  px=0; py=0; pz=0; qx=0; qy=0; qz=0; qw=1
  vx=0; vy=0; vz=0; speed=0; throttle=0; brake=0; steer=0
  rpm=950; redline=7000; gear=1; shifting=false
  drifting=false; driftAngle=0; driftTime=0; driftScore=0; airborne=false; airTime=0; boost=0
  wheels:CarState['wheels']=[wheel(),wheel(),wheel(),wheel()]
  health=100; damage:CarState['damage']=[0,0,0,0]; wrecked=false; horn=false; finished=false
  s=0; lateral=0; lap=1; checkpoint=0; rank=1; progress=0
  // Positive heading turns right from -Z. Positive pitch lifts the nose.
  yaw=0; pitch=0; roll=0; yawRate=0; pitchRate=0; rollRate=0
  inertia:number[]; ax=0; az=0; shiftTime=0; wet=0; sink=0; submerged=false
  side=0; energy=0; burst=0; spinning=0; tipped=0; crashYaw=0; reverseTime=0
  draft=0; power=1; grip=1; hitWait=new Float64Array(7)
  place={s:0,lateral:0,distance:0}; normal={x:0,y:1,z:0}
  penalty=0; lastValid=0; lapStart=0; best=0; finish=0; wreckTime=0; wrecks=0; stuck=0
  constructor(model:CarSpec,id:number,name:string){
    this.id=id; this.name=name; this.model=model; this.spec=model.id; this.player=id===0
    this.number=Number(model.title.slice(-2))+(id? id:0)
    const {mass:m,halfLength:l,halfWidth:w,height:h}=model
    this.inertia=[m*(4*l*l+h*h)/12,m*(l*l+w*w)/3,m*(4*w*w+h*h)/12]
  }
  put(g:Ground,progress:number,offset=0){
    const t=g.track,p=t.at(progress,offset),n=g.normal(p.x,p.z,this.normal)
    this.s=t.wrap(progress); this.progress=this.lastValid=progress; this.lateral=offset
    this.px=p.x; this.pz=p.z; this.py=g.height(p.x,p.z)
    this.yaw=Math.atan2(p.dx,-p.dz); this.pitch=Math.atan2(-n.x*p.dx-n.z*p.dz,n.y)
    this.roll=Math.atan2(n.x*p.dz-n.z*p.dx,n.y)
    this.vx=this.vy=this.vz=this.speed=this.yawRate=this.pitchRate=this.rollRate=this.crashYaw=0
    this.airborne=this.drifting=this.shifting=this.submerged=false
    this.airTime=this.driftTime=this.driftAngle=this.steer=this.side=this.spinning=this.tipped=this.stuck=0
    this.shiftTime=this.burst=this.boost=this.energy=this.ax=this.az=this.reverseTime=0
    this.gear=1; this.rpm=950
    this.pose()
    for(let i=0;i<4;i++){
      const w=this.wheels[i], a=i<2?this.model.axleFront:-this.model.axleRear,b=(i%2?1:-1)*this.model.trackHalf
      w.x=p.x+p.dx*a-p.dz*b; w.z=p.z+p.dz*a+p.dx*b; w.y=g.height(w.x,w.z)
      w.surface=g.surface(w.x,w.z,this.s,offset+b); w.drop=w.steer=w.slip=0; w.load=1; w.contact=true
    }
  }
  pose(){
    const h=this.yaw*-.5,p=this.pitch*.5,r=this.roll*.5
    const a=Math.cos(h),b=Math.sin(h),c=Math.cos(p),d=Math.sin(p),e=Math.cos(r),f=Math.sin(r)
    this.qx=a*d*e+b*c*f; this.qy=b*c*e-a*d*f; this.qz=a*c*f-b*d*e; this.qw=a*c*e+b*d*f
  }
  hurt(strength:number,nx:number,nz:number){
    const s=Math.sin(this.yaw),c=Math.cos(this.yaw),front=s*nx-c*nz,right=c*nx+s*nz
    const i=Math.abs(front)>Math.abs(right)?(front>0?0:1):(right>0?3:2)
    const loss=clamp((strength-3)*tune.damage,0,32)
    this.damage[i]=Math.min(1,this.damage[i]+loss/42); this.health=Math.max(0,this.health-loss)
    if(strength>tune.rollHit && Math.abs(right)>.69 && !this.tipped){
      this.tipped=2; this.rollRate=Math.sign(right)*7
    }
  }
}
