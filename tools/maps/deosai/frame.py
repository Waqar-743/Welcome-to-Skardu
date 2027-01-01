from geo import *

# World origin puts the centre of the race grid SE of the lake centre.
CX, CY = round((lake[0]+220-4352)/10)*10, round((lake[1]-120-3584)/10)*10
BASE, DAY = 4100, 16.65
X0, Z0, N = 2816, -5120, 1537
XC, ZC = lake[0]-CX, CY-lake[1]
def ease(x):
    t = np.clip(x,0,1)
    return t*t*(3-2*t)
def local(p):
    return (np.array(p)-[CX,CY])*[1,-1]
