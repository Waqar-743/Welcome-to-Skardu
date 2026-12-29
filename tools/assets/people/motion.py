"""Convert selected 60 Hz XSens BVHs into a small, looping set of rig tracks.
Source and license in CREDITS.md. Run from the repository root.
"""
from pathlib import Path
from zipfile import ZipFile
import re
import numpy as np
from scipy.spatial.transform import Rotation as R
from scipy.signal import find_peaks
from scipy.ndimage import gaussian_filter1d

def read(name):
    path='100STYLE/'+name.split('_')[0]+'/'+name+'.bvh'
    s=ZipFile('build/moves.zip').read(path).decode()
    header,frames=s.split('MOTION')
    xyz=np.loadtxt(frames.splitlines()[3:])
    names=re.findall(r'(?:ROOT|JOINT) (\w+)',header)
    offsets=np.array([list(map(float,row.split())) for row in re.findall(r'(?:ROOT|JOINT) \w+\s+\{\s+OFFSET ([^\n]+)',header)])*.01
    parents=[-1,0,1,2,3,4,5,4,7,8,9,4,11,12,13,0,15,16,17,0,19,20,21]
    n=len(xyz)
    rot=R.from_euler('YXZ',xyz[:,3:].reshape(-1,3),degrees=True).as_matrix().reshape(n,-1,3,3)
    pos=np.empty((n,len(names),3))
    pos[:,0]=xyz[:,:3]*.01
    for i,p in enumerate(parents[1:],1):
        pos[:,i]=pos[:,p]+rot[:,p]@offsets[i]
        rot[:,i]=rot[:,p]@rot[:,i]
    yaw=np.unwrap(np.arctan2(rot[:,0,0,2],rot[:,0,2,2]))
    forward=gaussian_filter1d(yaw,24)
    basis=R.from_euler('Y',np.pi-forward).as_matrix()
    local=lambda a:np.einsum('nij,nkj->nki',basis,a)
    p=local(pos-pos[:,:1])
    rot=basis[:,None]@rot@np.diag([-1,1,-1])
    return pos,p,rot

def align(a,b):
    a=a/np.linalg.norm(a,axis=-1,keepdims=True)
    b=b/np.linalg.norm(b,axis=-1,keepdims=True)
    return R.from_quat(np.column_stack([np.cross(a,b),1+(a*b).sum(1)]))

def tracks(pos,p,rot):
    # Reconstruct local joint rotations from elbow and wrist trajectories.
    # Source arms rest horizontally, ours are already hanging at the sides.
    chest=R.from_matrix(rot[:,4])
    head=chest.inv()*R.from_matrix(rot[:,6])
    angles=[chest,head]
    for s,arm in [(-1,12),(1,8)]:
        upper=chest.inv().apply(p[:,arm+1]-p[:,arm])
        lower=chest.inv().apply(p[:,arm+2]-p[:,arm+1])
        # Leave clearance for the loose sleeves at the sides.
        upper[:,0]=s*np.maximum(.057,s*upper[:,0])
        a=align(np.array([.066*s,-.28,.015]),upper)
        b=align(np.array([.019*s,-.285,-.067]),a.inv().apply(lower))
        angles.extend([a,b])
    return angles

def save(file,angles,channels):
    data=np.column_stack([r.as_quat() for r in angles]+channels)
    assert data.shape[1]==29 and np.isfinite(data).all()
    data.astype('<f4').tofile('build/'+file+'.bin')
    print(file,len(data),np.round(data.min(0),2),np.round(data.max(0),2))

def cycle(code,name):
    pos,p,rot=read(code)
    # Pick the straightest brisk complete left heel strike to heel strike,
    # inside the cut range supplied by the authors, away from turns.
    peaks=find_peaks(-p[:,21,2],distance=28,prominence=.35)[0]
    candidates=[]
    for a,b in zip(peaks,peaks[1:]):
        if a<400 or b>len(p)-420 or not 35<=b-a<=92:continue
        dist=np.linalg.norm(pos[b,0]-pos[a,0])
        mismatch=np.linalg.norm(p[b]-p[a])
        candidates.append((60*dist/(b-a)-.9*mismatch,a,b))
    score,a,b=max(candidates)
    print('cut',a,b)
    # Contact is slightly after maximal reach. Carry the residual ankle arc
    # into the recovery phase, while runtime IK handles stance.
    delay=4 if name=='walk' else 3
    idx=np.arange(a+delay,b+delay)
    y=pos[idx,0,1]
    p=p[idx];rot=rot[idx]
    angles=tracks(pos[idx],p,rot)
    # Heading is normalized per take. Remove the actor's gaze offset.
    for j,factor in [(0,.96),(1,.72)]:
        angle=angles[j].as_rotvec()
        angles[j]=R.from_rotvec((angle-angle.mean(0))*factor+([-.06 if name=='walk' else -.165,0,0] if j==0 else [.044,0,0]))
    toe=rot[:,21]
    pitch=np.arctan2(toe[:,2,1],toe[:,1,1])
    clearance=pos[idx,21,1]
    save(name,angles,[-.5*(p[:,21,0]+p[:,17,0]),y-y.mean(),clearance-clearance.min(),pitch-np.median(pitch[:7]),p[:,21,2]])

def standing(name):
    pos,p,rot=read('Neutral_ID' if name=='idle' else 'OnPhoneRight_ID')
    idx=np.arange(703,1423,3)
    angles=tracks(pos[idx],p[idx],rot[idx])
    if name=='talk':
        # The speaking take has one hand holding a phone. Keep its free arm,
        # and borrow the other hand from the gesturing take, lowered to chest.
        wpos,wp,wr=read('Waving_ID')
        gest=tracks(wpos,wp,wr)
        for j in [4,5]:
            motion=gest[j][idx-202].as_rotvec()
            angles[j]=R.from_rotvec(motion*[.58,.68,.44])
    for j in [0,1]:
        angle=angles[j].as_rotvec()
        angles[j]=R.from_rotvec((angle-angle.mean(0))*.85+([-.04,0,0] if j==0 else [.025,0,0]))
    sway=pos[idx,0,0]
    shift=np.clip(sway-sway.mean(),-.033,.033)
    height=pos[idx,0,1]
    # Blend the last half second into the start without a pause.
    k=12
    f=np.linspace(0,1,k)
    for j,r in enumerate(angles):
        dr=(r[-k:].inv()*r[:k]).as_rotvec()*f[:,None]
        r[-k:]=r[-k:]*R.from_rotvec(dr)
        angles[j]=r[k:]
    for track in [height,shift]: track[-k:]+=f*(track[:k]-track[-k:])
    save(name,angles,[shift[k:],height[k:]-height.mean()]+[np.zeros(len(idx)-k)]*3)

if __name__=='__main__':
    cycle('Neutral_FW','walk')
    cycle('Neutral_FR','run')
    standing('idle')
    standing('talk')
