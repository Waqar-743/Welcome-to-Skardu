"""Graded gravel profile, banks and event stations."""
from route import *

# s, water plane above datum, maximum depth, half-width of the stream
crossings = [(1000,49,.3125,9),(3084,41.25,.375,11),(4250,34.625,.40625,12)]
wash = (632,794)
mud = (1320,1550)
rocks = (4610,4860)
exposed = (4870,5350)
pins = [1694,1908,2078]
jumps = [340,1192,3512,5150]
adverse = [(2790,2920),(3216,3310),(5510,5650),(5940,6050)]
crowd = [[8,-1,18],[23,1,18],[58,-1,16],[1680,-1,14],[1920,1,15],
         [2430,-1,16],[6454,1,14]]

def zone(at, interval, margin):
    return ease((at-interval[0])/margin)*ease((interval[1]-at)/margin)

def description():
    origin = lonlat(CX,CY)
    section=lambda pair: [dict(s0=pair[0],s1=pair[1])]
    return dict(id='deosai',title='Deosai Plains',title_ur='میدان دیوسائی',subtitle='Sheosar Lake',
                base=BASE,length=length,half_width=3.5,difficulty='Difficult',day=DAY,power_scale=.82,
                latitude=origin[1],longitude=origin[0],crests=sorted(jumps+[2530,4850,5840]),
                bumps=[wash[0]],washboard=section(wash),
                fords=[dict(s0=c-w,s1=c+w,depth=d,level=v) for c,v,d,w in crossings],
                mud=section(mud),boulders=section(rocks),exposed=section(exposed),hairpins=pins,
                off_camber=[section(pair)[0] for pair in adverse],
                crowd=crowd,clear_rects=[[3580,-4610,287,152]],saplings=[],rivers=[],
                sector=540,tight_crest=2530,palette=dict(turf='#818744',water='#407478',peat='#44392F'))

def road_profile():
    h = filt(ground,30)
    h += (52.-h)*(1-ease((np.minimum(s,length-s)-84)/128))
    # Shallow cut into both faces of the steepest approaches.
    h += (filt(h,40)-h)*zone(s,(2280,2760),90)
    h += (filt(h,38)-h)*zone(s,(4260,4620),100)
    bank = filt(np.clip(curvature*3.2,-.080,.080),11)
    for section in adverse:
        k=zone(s,section,28)
        bank += (-.053*np.tanh(curvature*180)-bank)*k
    for c,v,d,w in crossings:
        delta=abs(s-c)
        # Near-parabolic shoal, then constant grade to the bank.
        target = v-d+d*np.where(delta<=w,(delta/w)**2,2*delta/w-1)
        target = np.minimum(target,v+1.2)
        h += (target-h)*(1-ease((delta-w-2)/70))
        bank *= ease((delta-w-3)/26)
    h = filt(h,4)
    for c,v,d,w in crossings:
        delta=abs(s-c)
        # Recover exact depth after smoothing the approaches.
        h += (v-d-h[c//2])*(1-ease((delta-w)/12))
        h += (v-d+d*(np.maximum(delta-2,0)/(w-2))**2-h)*(1-ease((delta-w+1)/4))
    for c in jumps:
        # Adapted from bake_track.py. Soft feet, rounded crown, straight exit.
        delta=abs(s-c)
        ramp=.090*np.minimum(np.clip(delta/4,0,1),np.clip((48-delta)/29,0,1))
        grade=-np.sign(s-c)*ramp
        h += np.cumsum(grade)*2-grade
    h += .019*np.sin(2*np.pi*(s-wash[0])/10.8)*zone(s,wash,18)
    return h,bank
