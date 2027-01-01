"""Audit the shipped arrays, independently of the source DEM. Run on Colab."""
from pathlib import Path
import numpy as np
import json,zlib
from scipy.spatial import cKDTree

out=Path(__file__).resolve().parents[3]/'game/maps/deosai'
def unpack(name,dtype='f4',n=1537):
    return np.frombuffer(zlib.decompress((out/(name+'.bin')).read_bytes()),dtype).reshape(n,n,-1)
h=unpack('rally_height')[...,0]
coarse=unpack('height',n=2049)[...,0]
mask=unpack('rally_mask','f2').astype(float)
meta=json.loads((out/'map.json').read_text())
route=json.loads((out/'rally.json').read_text())
pts=np.array(route['points'])
p=pts[:,[0,2]]
tan=np.roll(p,-1,0)-np.roll(p,1,0)
tan/=np.hypot(*tan.T)[:,None]
right=tan[:,::-1]*[-1,1]
curvature=np.array(route['curvature'])
s=np.arange(len(p))*2

def sample(xz,data=h):
    x,z=((xz-[2816,-5120])/2).T
    i,j=z.astype(int),x.astype(int)
    a,b=x-j,z-i
    return np.where(a+b<1,data[i,j]*(1-a-b)+data[i,j+1]*a+data[i+1,j]*b,
                    data[i+1,j+1]*(a+b-1)+data[i+1,j]*(1-a)+data[i,j+1]*(1-b))

edges=coarse[384:769,1376:1761]
for edge,fine in [(edges[0],h[0]),(edges[-1],h[-1]),(edges[:,0],h[:,0]),(edges[:,-1],h[:,-1])]:
    assert np.max(abs(np.interp(np.arange(1537)/4,np.arange(385),edge)-fine))==0
print('seam 0.0 m')
y=sample(p)
rise=np.diff(np.r_[y,y[:1]])
distance=np.hypot(*np.diff(np.vstack([p,p[:1]]),axis=0).T)
print('length, step',distance.sum(),distance.min(),distance.max(),'height',y.min(),y.max(),
      'climb',rise[rise>0].sum(),'grade %',min(rise)*50,max(rise)*50)
print('narrowest R',1/abs(curvature).max())
for c in meta['hairpins']:
    print('pin',c,1/curvature[c//2],np.degrees(curvature[abs(s-c)<85].sum()*2))
for c in route['jumps']:
    i=c//2
    k=(2*y[i]-y[i+2]-y[i-2])/16
    print('jump',c,'km/h',3.6*np.sqrt(9.81/k),'exit R',1/max(abs(curvature[i:i+40])))
for sec in meta['off_camber']:
    q=(s>=sec['s0'])&(s<=sec['s1'])
    adverse=np.sign(curvature[q])*(sample(p[q]+right[q]*3)-sample(p[q]-right[q]*3))/6
    print('adverse',sec,adverse.max())
for f in meta['fords']:
    c=int(f['s0']+f['s1'])//2
    i=c//2
    line=np.arange(c-22,c+22.01,.125)
    path=np.array([np.interp(line,s,t) for t in p.T]).T
    n=np.array([np.interp(line,s,t) for t in right.T]).T
    depths=[]
    for off in np.linspace(-3.5,3.5,15):
        loc=path+off*n
        depths.append(sample(loc,mask[...,1])-sample(loc))
    a=np.array(depths)
    print('ford',c,'depth',a.max(),'centre',a[7].max(),'wet',line[a[7]>0].min(),line[a[7]>0].max())
    assert a.max()<=.45 and a[:,len(line)//2].min()>.25
near=abs(mask[...,0])
def tri(h):
    return np.hypot(h[1:,:-1]-h[:-1,:-1],h[:-1,1:]-h[:-1,:-1])*.5
sl=np.maximum(tri(h),tri(h[::-1,::-1])[::-1,::-1])
for a,b in [(0,3.5),(3.5,6),(6,12),(12,24),(24,32)]:
    use=(near[:-1,:-1]>=a)&(near[:-1,:-1]<b)
    i,j=np.unravel_index((use*sl).argmax(),sl.shape)
    print('verge',a,b,'max',sl[i,j],'at',2*cKDTree(p).query([2816+j*2,-5120+i*2])[1],
          'p99',np.percentile(sl[use],99))
print('size',sum(f.stat().st_size for f in out.glob('*')))

# Every boundary vertex of a water mesh must be hidden in the ground.
pieces=json.loads((out/'water_index.json').read_text())
buf=(out/'water.bin').read_bytes()
for key,(start,n,raw) in pieces.items():
    water=zlib.decompress(buf[start:start+n])
    assert len(water)==raw
    nv,ni=np.frombuffer(water,'<i4',2)
    vertices=np.frombuffer(water,'<f4',nv*3,offset=8).reshape(-1,3)
    faces=np.frombuffer(water,'<i4',ni,offset=8+nv*16).reshape(-1,3)
    edges=np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[0,2]]])
    edges,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
    boundary=vertices[edges[counts==1]]
    fractions=np.linspace(0,1,17)[None,:,None]
    edge=(boundary[:,0:1]+fractions*(boundary[:,1:2]-boundary[:,0:1])).reshape(-1,3)
    gap=edge[:,1]-sample(edge[:,[0,2]])
    print('water',key,'vertices',nv,'tris',ni//3,'max height above ground on rim',gap.max(),
          'points above ground',(gap>.002).sum(),'worst vertex',edge[gap.argmax()])
    assert gap.max()<=.002
    for f in meta['fords']:
        i=int((f['s0']+f['s1'])/4)
        delta=vertices[:,[0,2]]-p[i]
        near=(abs(delta@right[i])<=4.0)&(abs(delta@tan[i])<=(f['s1']-f['s0'])*.5)
        assert near.any() and np.all(vertices[near,1]==f['level'])
# True triangle interpolation at 1 m intervals, including the loop join.
half=(p+np.roll(p,-1,0))/2
yy=np.column_stack([y,sample(half)]).ravel()
print('grade every metre %',np.diff(np.r_[yy,yy[:1]]).min()*100,np.diff(np.r_[yy,yy[:1]]).max()*100)
for key in ['mud','boulders','exposed','washboard']:
    seq=meta[key][0]
    use=(s>=seq['s0'])&(s<=seq['s1'])
    print(key,'min, max road m',y[use].min(),y[use].max(),
          'drop 35 m right',np.max(y[use]-sample(p[use]+right[use]*35)))
# Global gap excludes the adjacent 120 m of the same ribbon.
dist,idx=cKDTree(p).query(p,k=124)
delta=abs(idx-np.arange(len(p))[:,None])
print('ribbon gap',dist[np.minimum(delta,len(p)-delta)>60].min())
assert np.max(abs(yy[1:]-yy[:-1]))<.26
assert np.max(abs(curvature))<.05
assert np.max(abs(distance-2))<.01
assert np.max(abs(pts[:,1]-y))<.10

