"""Dry run from repo root. NumPy only for geometry, no files written."""
import random
from math import *
from pathlib import Path
import numpy as np
import pilot

class V(np.ndarray):
	def __new__(cls,p): return np.asarray(p,dtype=float).view(cls)
	def normalized(self): return self/np.linalg.norm(self)
	def orthogonal(self): return V(np.cross(self,np.eye(3)[np.argmin(abs(self))]))
	def cross(self,u): return V(np.cross(self,u))

class Matrix:
	@staticmethod
	def Rotation(t,n,axis):
		assert axis=="X"
		return np.array([[1,0,0],[0,cos(t),-sin(t)],[0,sin(t),cos(t)]])

def source(name):
	return Path("tools/cars/"+name+".py").read_text(encoding="utf-8-sig")

build=source("build")
exec(build[build.index("random.seed"):build.index("rng=")])
exec(build[build.index("uv={}"):build.index("wheel_occluder=")])
counts={}
wheels=[]
# Original generator counts, before Blender decimation. Exterior includes
# 2600 dashboard triangles, four tyres and the auxiliary lamps.
baseline=dict(jeep=29698,wagon=29268,pickup=30713,compact=30028)
errors=[]
def save(name,lod=2600):
	p=np.array(verts,dtype=np.float32)[:,[0,2,1]]*[1,1,-1]
	if name in baseline:
		assert 2 in metal and tags.count(PAINT)>0
		assert sum(.624<y<.735 for x,y in uv.values())==16
		assert p[:,1].min()>.1 and p[:,1].max()<2.2 and np.max(abs(p[:,0]))<1.15
		# Check all four liner crests against the actual radial tyre envelope.
		liner=p[np.array(tags)==LINER]
		for side in [-1,1]:
			for z in [-a,a]:
				q=liner[(liner[:,0]*side>0)&(abs(liner[:,2]-z)<.52)]
				assert len(q)==38
				radius=np.linalg.norm(q[:,1:]-(.39,z),axis=1)
				assert np.max(abs(radius-.474))<1e-5
				assert wheels[0]*(1.106 if a>1.4 else 1)+(.041 if a>1.4 else 0)<radius.min()
	if name=="tyre":
		wheels.append(np.linalg.norm(p[:,1:],axis=1).max())
		assert abs(wheels[0]-.39)<1e-6
		assert np.max(abs(p[:,0]))<.15
	if name.startswith("cabin_"):
		assert set(x for x,y in uv.values() if x>1.5)==set(range(2,9))
		hands=p[[i for i,q in uv.items() if q==(2,1.23)]]
		for sign in [-1,1]:
			elbow=hands[(hands[:,2]>.199)&((hands[:,0]-.39)*sign>0)]
			# Last ring stays buried in the pilot sleeve at either steering lock.
			assert len(elbow)==12
			assert np.linalg.norm(elbow.mean(0)-[.39+sign*.224,1.008,.202])<.006
		assert any(q==(2,.82) for q in uv.values())
	assert np.isfinite(p).all() and len(p)==len(colors)==len(tags)
	assert len(faces)==len(metal)
	counts[name]=sum(len(f)-2 for f in faces)
	print(name,counts[name],p.min(0).round(3),p.max(0).round(3))
	for size in set(map(len,faces)):
		f=np.array([q for q in faces if len(q)==size])
		q=p[f]
		n=np.cross(q,np.roll(q,-1,axis=1)).sum(1)
		bad=np.where(np.linalg.norm(n,axis=1)<1e-10)[0]
		if len(bad): errors.append((name,size,len(bad),q[bad[0]].round(5)))
	for lst in (verts,faces,colors,metal,uv,tags): lst.clear()

for script in ("chassis","body","cabin"): exec(source(script))
pilot.mesh=[]
for standing in (False,True):
	data=pilot.geometry(standing)
	assert np.isfinite(data).all()
	p=data[:,:,:3]
	n=np.cross(p[:,2]-p[:,0],p[:,1]-p[:,0])
	assert np.all(np.linalg.norm(n,axis=1)>1e-14)
	assert np.allclose(np.linalg.norm(data[:,:,3:6],axis=2),1.)
	assert np.all((n*data[:,:,3:6].mean(1)).sum(1)>0)
	if standing:
		assert p[:,:,1].min()==0 and p[:,:,1].max()<1.88
		continue
	seated=len(data)
	# Match model.gd's rival filter. Exclude the hair tie, skin and name strips.
	jacket=((data[:,:,9]<.1)&(p[:,:,1]<=1.46)).all(1)
	rival=int(jacket.sum())+31*24
	assert data[jacket,:,11].min()>.85
	head=p[p[:,:,1]>1.46]
	assert head[:,1].max()+.04<1.8 and head[:,2].max()+.05<.49
for car,was in baseline.items():
	base=counts[car]+4*counts["tyre"]+(0 if car=="jeep" else 816)
	dash=base+counts["cabin_"+car]
	near=base+2600+rival
	# Previous seated jacket 1,380 plus helmet 744.
	old=was-5548+1380+744
	print(car,"exterior / onboard / showroom / rival",base+2600+seated,dash+seated,dash+len(data),near,
	      "rival change %.2f%%"%(100*(near/old-1)))
	assert dash+max(seated,len(data))<=45000
	assert near<=old*1.1
assert not errors,errors
