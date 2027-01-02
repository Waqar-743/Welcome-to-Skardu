import { clamp } from '../core/types.ts'
import type { Ground } from '../map/ground.ts'

export function signature(g:Ground){
  const t=g.track
  let key=t.halfWidth*100
  for(const data of [t.x,t.z]){
    const bits=new Uint32Array(data.buffer)
    for(let i=0;i<bits.length;i++)key=Math.imul(key^bits[i],16777619)
  }
  return key
}
export function buildLine(g:Ground){
  const line=new Float32Array(g.track.count)
  for(const stride of [16,8,4,2,1])for(let pass=0;pass<4;pass++)relax(g,line,stride)
  return line
}
function relax(g:Ground,line:Float32Array,stride:number){
    const t=g.track,n=t.count
    const edge=t.halfWidth-2.15
    // Relax the chord error along the local normal, coarse first to see the entire corner.
    for(let i=0;i<n;i++){
      const a=(i+n-stride)%n,b=(i+stride)%n
      const x=(t.x[a]-t.dz[a]*line[a]+t.x[b]-t.dz[b]*line[b])*.5-t.x[i]
      const z=(t.z[a]+t.dx[a]*line[a]+t.z[b]+t.dx[b]*line[b])*.5-t.z[i]
      line[i]=clamp(.65*line[i]+.35*(z*t.dx[i]-x*t.dz[i]),-edge,edge)
    }
}

