"""Stream cross sections and water triangles. RG half mask shares the vertex levels."""
from stage import *
import zlib,struct

def streams(x,z,h,level,near,station,lat):
    # Springs in the side hollows, flowing down to the right except at
    # the southern outflow. Taper banks and wet widths at both ends.
    layers=[]
    levels = np.where(near<16,level,-1000.).astype('f')
    layers.append((levels==level,level,[0,0],8))
    for c,v,d,w in crossings:
        i=c//2
        delta=np.stack([x-p[i,0],z-p[i,1]],-1)
        t=(delta@side[i])*(-1 if c==4250 else 1)
        a=delta@direction[i]
        k=ease((abs(t)-6)/9)
        bend=(3.6*np.sin(t/15)+2.1*np.sin(t/6.5))*k
        span=np.where(t>0,60,68)
        tail=ease((abs(t)-span+20)/20)
        width=w*(1-.38*k)
        dist=abs(a-bend)
        slope = {1000:np.where(t<0,.234,.153),3084:np.where(t<0,.050,.028),4250:.024}[c]
        plane=np.round((v-slope*np.sign(t)*np.maximum(abs(t)-7,0))*32)/32
        bed=plane-d*(1+.36*k)+(d+.15*k)*(dist/width)**2+1.0*tail
        edge=ease((width+20-dist)/16)*ease((span+10-abs(t))/14)
        h += (np.minimum(bed,plane+1.36)-h)*edge*k
        inside=(abs(t)<span-6)&(dist<width+3)&(near>18)
        # Only triangles with a submerged vertex. Force a dry border before
        # the end of the ribbon, including on a transverse slope.
        border=inside&~nd.binary_erosion(inside)
        h[border]=np.maximum(h[border],plane[border]+.09)
        levels[inside]=plane[inside]
        layers.append((inside&(h<plane),plane,side[i]*(-1 if c==4250 else 1),1))
    # Carry each level a few metres onto the dry bank, so the stones of the bed thin out there.
    dry=levels<-999
    d,i=nd.distance_transform_edt(dry,return_indices=True)
    beside=levels[i[0],i[1]]
    apron=dry&(d<8)&(h>beside+.05)
    levels[apron]=beside[apron]
    return levels,layers

def write_water(x,z,h,layers):
    pts=[];col=[];inds=[]
    for take,level,flow,stride in layers:
        mask=take[::stride,::stride]
        # Wet cell plus one dry cell to hide the edge inside the bank.
        mask=nd.maximum_filter(mask,3)
        i,j=np.nonzero(mask[:-1,:-1])
        keys=np.stack([np.r_[i,i,i+1,i+1],np.r_[j,j+1,j,j+1]],axis=1)
        u,inv=np.unique(keys,axis=0,return_inverse=True)
        inv=inv.reshape(4,-1)+sum(map(len,pts))
        r,c=(u*stride).T
        y=np.broadcast_to(level,h.shape)[r,c]
        pts.append(np.c_[x[r,c],y,z[r,c]])
        colour=np.empty((len(r),4))
        colour[:,0]=np.clip((y-h[r,c])/6,0,1)
        colour[:,1:3]=np.asarray(flow)*.5+.5
        colour[:,3]=stride==1
        col.append(colour)
        inds.append(np.stack([inv[0],inv[1],inv[2],inv[1],inv[3],inv[2]],axis=1))
    verts=np.vstack(pts).astype('<f4')
    tri=np.vstack(inds).astype('<i4')
    from shore import tuck
    tuck(verts,tri,h)
    raw=struct.pack('<2i',len(verts),tri.size)+verts.tobytes()+np.uint8(np.vstack(col)*255).tobytes()+tri.tobytes()
    packed=zlib.compress(raw,9)
    (OUT/'water.bin').write_bytes(packed)
    (OUT/'water_index.json').write_text(json.dumps({'6,2':[0,len(packed),len(raw)]}))
    print('water triangles',tri.size//3)
