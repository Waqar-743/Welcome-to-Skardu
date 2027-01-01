"""Control points in metres east and north of Sheosar. Station spacing 2 m."""
from frame import *
from scipy.interpolate import splprep,splev
from scipy.signal import find_peaks

ctrl = [
    (-410,827),(-320,827),(-215,814),(-85,725),(30,625),(185,575),(340,506),
    (485,397),(604,359),(758,262),(855,235),(954,247),(1017,251),(1067,227),
    (1071,187),(1025,166),(969,178),(907,166),(898,132),(950,111),(1017,107),
    (1034,70),(993,42),(937,60),(875,90),(792,67),(755,-38),(794,-152),(752,-271),(738,-394),
    (682,-486),(568,-553),(502,-650),(436,-690),(350,-670),(245,-692),
    (106,-764),(-25,-758),(-135,-792),(-245,-845),(-350,-922),(-452,-953),
    (-548,-915),(-613,-810),(-671,-728),(-705,-655),(-694,-589),(-744,-495),
    (-745,-363),(-806,-234),(-792,-124),(-737,-5),(-720,128),(-747,203),(-714,310),
    (-755,461),(-715,560),(-746,683),(-702,785),(-590,827),(-500,827)]
c = local(np.array(ctrl)+lake)
t,_ = splprep(np.vstack([c,c[:1]]).T,s=0,per=True)
q = np.array(splev(np.linspace(0,1,40001),t)).T
arc = np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]
length = 6480
q = (q-[XC,ZC])*(length/arc[-1])+[XC,ZC]
s = np.arange(0,length,2)
p = np.array([np.interp(s,arc*length/arc[-1],axis) for axis in q.T]).T
direction = np.roll(p,-1,0)-np.roll(p,1,0)
direction /= np.hypot(*direction.T)[:,None]
side = direction[:,::-1]*[-1,1]
angle = np.arctan2(*direction[:,::-1].T)
curvature = nd.gaussian_filter1d((np.roll(angle,-1)-np.roll(angle,1)+np.pi)%(2*np.pi)-np.pi,2,mode='wrap')/4
ground = dem(CX+p[:,0],CY-p[:,1])-BASE
def filt(h,r):
    return nd.gaussian_filter1d(h,r/2,mode='wrap')
profile = filt(ground,22)
if __name__=='__main__':
    grade=np.gradient(profile,2)
    print('length',arc[-1],length,'base',XC,ZC,'grade',abs(grade).max())
    print('s,e,n,h,grade%,R')
    for i in range(0,len(p),30):
        print('%4d %5d %5d %4d %3d %4d'%(s[i],p[i,0]-XC,ZC-p[i,1],profile[i],100*grade[i],np.clip(1/curvature[i],-999,999)))
    print('tight',[(int(s[i]),round(1/curvature[i],1).item()) for i in find_peaks(abs(curvature),height=1/60,distance=10)[0]])
