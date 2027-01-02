import { Vector3, Quaternion } from 'three'
import type { Context } from '../core/context.ts'
import type { Rock } from '../map/ground.ts'
import { clamp, smooth, type CameraMode, type CarState } from '../core/types.ts'
import { CARS } from '../sim/specs.ts'

export class CarCamera {
  mode: CameraMode
  private ctx: Context
  private rocks: Rock[] = []
  private pos = new Vector3()
  private aim = new Vector3()
  private arm = new Vector3()
  private q = new Quaternion()
  private yaw = 0
  private last = ''
  private kick = 0
  private fall = 0
  private dip = 0
  private tv = new Vector3()
  private cut = -1

  constructor(ctx: Context) { this.ctx = ctx; this.mode = ctx.settings.camera }
  shake(strength: number) { this.kick = Math.max(this.kick, Math.min(1, strength)) }
  private frame(fov: number, exterior = true) {
    const {camera, ground} = this.ctx, p = camera.position
    if (exterior) {
      p.y = Math.max(p.y, ground.height(p.x,p.z)+.42, ground.waterLevel(p.x,p.z)+.32)
      ground.rocksNear(p.x,p.z,1,this.rocks)
      for (const r of this.rocks) p.y = Math.max(p.y, r.y + r.r*1.5 + .35)
    }
    camera.lookAt(this.aim)
    const near = exterior ? .18 : .045
    if (camera.fov !== fov || camera.near !== near) {
      camera.fov = fov; camera.near = near; camera.updateProjectionMatrix()
    }
  }
  update(dt: number,c: CarState,back: boolean) {
    const {camera,settings} = this.ctx, s = CARS[c.spec], p = camera.position
    const speed = smooth(0,165,Math.abs(c.speed)), mode = back ? 'back' : this.mode
    this.q.set(c.qx,c.qy,c.qz,c.qw)
    this.pos.set(c.px,c.py,c.pz)
    const snap = this.last !== mode || p.distanceToSquared(this.pos)>400
    this.last = mode
    this.kick *= Math.exp(-8*dt)
    this.dip *= Math.exp(-7*dt)
    if (c.airborne) this.fall = Math.min(.38,c.airTime*.45)
    else if (this.fall) { this.dip = this.fall; this.fall = 0 }
    const t = this.ctx.time()
    const vibration = settings.shake ? (this.kick*.23 + speed*.014)*Math.sin(t*59) : 0
    if (mode === 'bonnet' || mode === 'cockpit') {
      const cab = mode === 'cockpit'
      p.set(cab ? .39 : 0, (cab ? 1.535 : 1.39)*s.height/1.86+vibration, cab ? .254 : -.76).applyQuaternion(this.q).add(this.pos)
      this.aim.set(c.steer*.28,cab ? -.89 : -.55,-5).applyQuaternion(this.q).add(p)
      this.frame((cab ? 77 : 68)+speed*6,false)
      return
    }
    this.arm.set(0,0,1).applyQuaternion(this.q)
    const mix = smooth(15,65,c.speed)*.45
    const target = Math.atan2(this.arm.x-mix*c.vx*.036,this.arm.z-mix*c.vz*.036)+(back ? Math.PI : 0)
    const d = target-this.yaw
    this.yaw = snap ? target : this.yaw+Math.atan2(Math.sin(d),Math.cos(d))*(1-Math.exp(-7*dt))
    const far = mode === 'far', length = s.halfLength+(far ? 7 : 4.1)-speed*.25
    this.arm.set(Math.sin(this.yaw),0,Math.cos(this.yaw))
    this.aim.copy(this.pos).addScaledVector(this.arm,-3.5)
    this.aim.y += 1.06
    this.pos.addScaledVector(this.arm,length)
    this.pos.y += (far ? 4.25 : 2.68)-speed*.62-(settings.shake ? this.dip : 0)
    if (!snap) { p.x += c.vx*dt*.86; p.y += c.vy*dt*.5; p.z += c.vz*dt*.86 }
    p.lerp(this.pos,snap ? 1 : 1-Math.exp(-11*dt))
    p.y += vibration
    this.frame(56+speed*15+clamp(c.boost,0,1)*5)
  }
  orbit(t: number,c: CarState) {
    this.last = ''
    this.aim.set(c.px,c.py+.94,c.pz)
    const a = 2.42+t*.19
    this.ctx.camera.position.set(Math.sin(a)*5.8,.68+.4*Math.sin(t*.27),Math.cos(a)*5.8)
      .applyQuaternion(this.q.set(c.qx,c.qy,c.qz,c.qw)).add(this.aim)
    this.frame(39)
  }
  replay(t: number,c: CarState,dt: number) {
    const cut = Math.floor(t/5)
    if (cut%3===2) {
      const old = this.mode; this.mode = 'far'; this.update(dt,c,false); this.mode = old
      this.cut = -1; return
    }
    if (this.cut !== cut) {
      const a = this.ctx.ground.track.at(c.s+Math.max(12,Math.abs(c.speed)*.68), (cut%2 ? -1 : 1)*(this.ctx.ground.track.halfWidth+2.2))
      this.tv.set(a.x,this.ctx.ground.height(a.x,a.z)+2.3,a.z)
      this.cut = cut
    }
    this.last = ''
    this.ctx.camera.position.copy(this.tv)
    this.aim.set(c.px,c.py+1,c.pz)
    this.frame(clamp(540/this.tv.distanceTo(this.aim),14,55))
  }
}

