"""Seeded 4-cylinder pulse train, induction, transmission and ground layers."""
import numpy as np
import wave
from scipy.signal import butter,sosfilt
rng=np.random.default_rng(61)
rate=22050
t=np.arange(rate*2)/rate
def noise(lo,hi):
    x=sosfilt(butter(2,[lo,hi],fs=rate,btype="band",output="sos"),rng.standard_normal(len(t)))
    return x/np.std(x)
def save(name,x,loop=True):
    if loop:
        # Overlap last 50 ms onto the start, preserving the period of engine layers separately.
        if name.startswith("motor"):
            x[:75]=np.linspace(x[-1],x[75],75)
        else:
            n=1102
            x[:n]+=np.linspace(1,0,n)*(x[-n:]-x[:n])
            x=x[:-n]
    with wave.open("game/vehicles/"+name+".wav","wb") as f:
        f.setparams((1,2,rate,0,"NONE",""))
        f.writeframes((x/max(abs(x))*30000).astype('<i2').tobytes())
for rpm in [960,2160,3600,5040]:
    x=np.zeros_like(t)
    for i in range(rpm//15):
        a=(t-i*30/rpm-rng.normal(0,.00043))%2
        x+=[1,.84,.91,1.05][i%4]*rng.uniform(.81,1.17)*np.exp(-a*91)*(np.sin(a*640)+.47*np.sin(a*1370)+.27*np.sin(a*2520))
    save("motor"+str(rpm),np.tanh(x+.095*noise(58,880)+.04*noise(640,3200)))
save("intake",noise(120,1400)*(.6+.3*np.sin(t*335)))
save("wind",noise(60,510))
save("gravel",noise(160,4300)*(.35+abs(noise(5,30))))
save("skid",noise(440,1740)+noise(620,750))
save("whine",np.sin(t*2050+np.sin(t*9))+.35*np.sin(t*4100)+.66*noise(260,620))
save("horn",np.tanh(1.8*np.sin(t*2500)+np.sin(t*3210)))
for name,hz,d in [("clunk",162,32),("thump",66,9),("crash",97,6)]:
    a=t[:int(rate*5/d)]
    save(name,(np.sin(a*hz*6.28)+noise(48,hz*5)[:len(a)]+noise(50,5100)[:len(a)]*np.exp(-a*28))*np.exp(-a*d),False)
