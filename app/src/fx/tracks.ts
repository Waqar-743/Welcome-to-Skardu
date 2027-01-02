import { BufferAttribute, BufferGeometry, DoubleSide, DynamicDrawUsage, Mesh, ShaderMaterial } from 'three'
import type { Context } from '../core/context.ts'
import type { CarState } from '../core/types.ts'
import { COMMON, shared } from '../gfx/shared.ts'

const slots=2048 // 512 m of parallel metre-long tyre marks
export class Tracks {
  private ctx: Context
  private last: Float64Array
  private next=0
  private points=new BufferAttribute(new Float32Array(slots*12),3).setUsage(DynamicDrawUsage)
  private data=new BufferAttribute(new Float32Array(slots*16),4).setUsage(DynamicDrawUsage)
  private mesh:Mesh<BufferGeometry,ShaderMaterial>
  private clock={value:0}
  constructor(ctx:Context,n:number){
    this.ctx=ctx
    this.last=new Float64Array(n*4*6)
    const g=new BufferGeometry()
    const ids=new Uint16Array(slots*6)
    for(let i=0;i<slots;i++){
      const j=i*4
      ids.set([j,j+1,j+2,j+2,j+1,j+3],6*i)
    }
    g.setIndex(new BufferAttribute(ids,1))
    g.setAttribute('position',this.points)
    g.setAttribute('track',this.data)
    this.mesh=new Mesh(g,new ShaderMaterial({
      uniforms:{...shared(),now:this.clock},side:DoubleSide,transparent:true,depthWrite:false,
      polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2,
      vertexShader:`
        attribute vec4 track;
        varying vec3 ray;
        varying vec4 mark;
        uniform float now;
        void main(){
          mark=track;
          mark.w*=1.-smoothstep(6.,14.,now-track.z);
          ray=position-cameraPosition;
          gl_Position=projectionMatrix*viewMatrix*vec4(position,1.);
        }`,
      fragmentShader:COMMON+`
        varying vec3 ray;
        varying vec4 mark;
        void main(){
          float tread=step(.3,fract(mark.y*8.+abs(mark.x)*.43));
          float groove=mix(.67,1.,tread)*(.78+.22*sin(mark.x*15.));
          float edge=1.-smoothstep(.73,1.,abs(mark.x));
          gl_FragColor=vec4(grade(haze(vec3(.044,.032,.022),ray,cameraPosition.y)),edge*groove*mark.w);
        }`
    }))
    this.mesh.material.forceSinglePass=true
    this.mesh.frustumCulled=false
    this.mesh.renderOrder=1
    ctx.scene.add(ctx.adopt(this.mesh,{cast:false}))
  }
  update(dt:number,cars:CarState[]){
    this.clock.value+=dt
    const a=this.last, g=this.ctx.ground
    let dirty=false
    for(let i=0;i<cars.length;i++){
      const c=cars[i]
      for(let j=0;j<4;j++){
        const w=c.wheels[j], k=6*(i*4+j)
        const asphalt=w.surface==='asphalt' && this.ctx.weather!=='snow'
        const opacity=asphalt ? Math.max(0,w.slip-.29)*.82 : .36+w.slip*.22
        if(!w.contact || w.water>.025 || opacity<.055){a[k+5]=0;continue}
        const dx=w.x-a[k], dz=w.z-a[k+1], d=Math.sqrt(dx*dx+dz*dz)
        if(a[k+5] && d<.38)continue
        const yaw=Math.atan2(2*(c.qw*c.qy+c.qx*c.qz),1-2*(c.qy*c.qy+c.qx*c.qx))+w.steer
        const x=.124*Math.cos(yaw),z=-.124*Math.sin(yaw)
        if(a[k+5] && d<3.5){
          const n=this.next++%slots*4
          for(let h=0;h<4;h++){
            const side=(h%2)*2-1
            const px=h<2?a[k]+side*a[k+2]:w.x+side*x
            const pz=h<2?a[k+1]+side*a[k+3]:w.z+side*z
            this.points.setXYZ(n+h,px,g.height(px,pz)+.018,pz)
            this.data.setXYZW(n+h,side,a[k+4]+(h<2?0:d),this.clock.value,opacity)
          }
          this.points.addUpdateRange(n*3,12);this.data.addUpdateRange(n*4,16)
          a[k+4]=(a[k+4]+d)%128
          dirty=true
        }
        a[k]=w.x;a[k+1]=w.z;a[k+2]=x;a[k+3]=z;a[k+5]=1
      }
    }
    if(dirty){this.points.needsUpdate=true;this.data.needsUpdate=true}
  }
  dispose(){this.mesh.removeFromParent();this.mesh.geometry.dispose();this.mesh.material.dispose()}
}
