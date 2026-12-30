"""Bakes the race area: a 2 m height grid cut from the real 8 m map, wind-shaped dunes, and the 5 km piste carved into it.
Run: python tools/track/bake_track.py        Then run tools/track/pack_levels.gd for river levels.
Writes rally_{height,mask}.bin, rally_surface.png and rally.json, with a preview in build/track.png.
"""
import json, pathlib, re, zlib
import numpy as np
from scipy import ndimage as nd
from scipy.interpolate import splprep, splev
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
R = pathlib.Path(__file__).resolve().parents[2]; W = R / "game/world_data"
X0, Z0, SIZE, CELL = 2816.0, -5120.0, 3072.0, 2.0; N = int(SIZE / CELL) + 1; LENGTH = 5000.0; HALF_W = 5.0
DUNE_HEIGHT = 1.0  # Larger values raise the wind-built ridges (rebake, then run pack_levels.gd).
DAY = float(re.search(r"const DAY := ([\d.]+)", (R / "game/settings.gd").read_text()).group(1))
H8 = np.frombuffer(zlib.decompress((W / "height.bin").read_bytes()), np.float32).reshape(2049, 2049)
gx, gz = np.meshgrid(X0 + np.arange(N) * CELL, Z0 + np.arange(N) * CELL)
u, v = (gx + 8192) / 8, (gz + 8192) / 8
smooth = nd.map_coordinates(H8.astype(np.float64), [v, u], order=3, mode="nearest").astype(np.float32)
# exactly the coarse triangles at the rim, so the two grids meet without a step
j, i = np.minimum(u.astype(int), 2047), np.minimum(v.astype(int), 2047); a, b = u - j, v - i
lo = H8[i, j] + (H8[i, j + 1] - H8[i, j]) * a + (H8[i + 1, j] - H8[i, j]) * b
hi = H8[i + 1, j + 1] + (H8[i + 1, j] - H8[i + 1, j + 1]) * (1 - a) + (H8[i, j + 1] - H8[i + 1, j + 1]) * (1 - b)
tri = np.where(a + b < 1, lo, hi)
rim = np.minimum.reduce([gx - X0, X0 + SIZE - gx, gz - Z0, Z0 + SIZE - gz]); k = np.clip(rim / 48, 0, 1); k = k * k * (3 - 2 * k)
rng = np.random.default_rng(75)
def noise(m): s = nd.gaussian_filter(rng.standard_normal((N, N)), m / CELL, mode="wrap"); return (s / s.std()).astype(np.float32)
sp = np.asarray(Image.open(W / "splat.png"))
water = nd.map_coordinates(sp[..., 3].astype(np.float32) / 255, [v - .5, u - .5], order=1, mode="nearest")

def ease(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)

# No new sand on the bank or the outer 48 m. Start easing in beyond both.
shore = nd.distance_transform_edt(water < .015) * CELL
field = ease((shore-30)/72) * ease((rim-48)/94)
floor = nd.gaussian_filter(smooth, 26/CELL)
base = smooth + (floor-smooth)*field
wind = np.array([.86, .51])
d1 = gx*wind[0] + gz*wind[1]
d2 = -gx*wind[1] + gz*wind[0]

def ridges(wave, low, high):
    # The tips advance downwind where the crosswind envelope thins.
    arc = np.cos(6.28*d2/(wave*1.68) + .83*noise(wave*.62))
    size = ease(.57 + .26*noise(wave*.47) + .22*arc)
    gap = ease(1.08 + .39*noise(wave*.62) + .30*arc)
    amp = (low+(high-low)*size)*gap
    phase = (d1 + wave*(.103*noise(wave*.76) + .091*arc)) % wave
    # Linear slip face. Vary its length with the sand supply, not its angle.
    lee = np.maximum(amp/.56, wave*.035)
    back = (phase-lee)/(wave-lee)
    shape = np.where(phase < lee, 1-phase/lee, back**2*(1.78-.78*back))
    return amp*shape

big = ridges(146, 15, 25)
small = ridges(32, 1.8, 4)
dunes = (big + small*(1-.5*ease(big/9)) + .26*noise(8) - 3.5)*DUNE_HEIGHT
base += field*nd.gaussian_filter(dunes, .78/CELL)
# --- the piste
CTRL = [(4179,-2663),(4052,-2647),(3941,-2572),(3815,-2505),(3672,-2566),(3573,-2699),(3672,-2872),(3798,-2996),(3743,-3139),(3735,-3290),(3862,-3417),(3846,-3568),(3965,-3695),(4052,-3838),(4171,-3917),(4227,-4044),(4338,-4171),(4473,-4147),(4501,-4080),(4433,-4016),(4433,-3949),(4552,-3869),(4552,-3766),(4441,-3695),(4306,-3616),(4227,-3465),(4052,-3354),(3937,-3227),(4013,-3068),(4155,-3060),(4211,-2996),(4179,-2917),(4259,-2858),(4378,-2850),(4433,-2774),(4393,-2687),(4282,-2663)]   # world metres
ANCHOR = np.array([3672., -2566.])      # the cliff-top bend above the Indus stays put while the loop is scaled to its length
def curve(scale):
    c = np.array(CTRL, float); c = ANCHOR + (c - ANCHOR) * scale; c = np.vstack([c, c[:1]])
    t, _ = splprep(c.T, s=0, per=True); q = np.array(splev(np.linspace(0, 1, 40001), t)).T; l = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]; return q, l
s0, s1 = .6, 1.4
for _ in range(40):
    s = (s0 + s1) / 2; q, l = curve(s); s0, s1 = (s, s1) if l[-1] < LENGTH else (s0, s)
print("scale", round(s, 3), "length", round(l[-1], 1))
STEP = 2.0; n = int(LENGTH / STEP); at = np.arange(n) * STEP; P = np.stack([np.interp(at, l, q[:, 0]), np.interp(at, l, q[:, 1])], 1)
T = np.roll(P, -1, 0) - np.roll(P, 1, 0); T /= np.hypot(*T.T)[:, None]; SIDE = np.stack([-T[:, 1], T[:, 0]], 1)   # to the driver's right (+X east, +Z south)
ang = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); kap = nd.gaussian_filter1d((np.roll(ang, -1) - np.roll(ang, 1) + np.pi) % (2 * np.pi) - np.pi, 3, mode="wrap") / (2 * STEP)   # + turns right
def sample(g, p): return nd.map_coordinates(g, [(p[:, 1] - Z0) / CELL, (p[:, 0] - X0) / CELL], order=1)
# Graded road. Keep the existing resistance map for the pilot and saved times.
x, z = P.T
def blob(cx, cz, rx, rz):
    return np.exp(-(((x-cx)/rx)**2 + ((z-cz)/rz)**2)**1.6)
f = np.clip(blob(4600,-4270,560,500) + .60*blob(4350,-3820,360,320)
            + .30*blob(3500,-4450,420,330) + .30*blob(4850,-2850,330,230), 0, 1)

# Control elevations in map metres. Leave room on either side of each lip
# for the approach and landing, with a broad compression below the long climb.
knots = [(0,56), (140,56), (228,63), (322,58), (432,64), (532,59), (662,59),
         (738,65), (830,55), (934,54), (1050,50), (1150,56), (1220,49), (1318,48),
         (1430,55), (1546,46), (1620,51), (1716,46), (1820,47), (1930,65),
         (1990,58), (2058,67), (2160,59), (2240,61), (2340,61), (2430,69),
         (2560,58), (2680,63), (2770,57), (2860,64), (2950,59), (3060,72),
         (3160,66), (3270,66), (3410,48), (3500,59), (3610,59), (3730,53),
         (3800,58), (3960,54), (4050,62), (4160,55), (4280,60), (4390,56),
         (4480,63), (4580,56), (4710,66), (4790,61), (4880,56), (5000,56)]
prof = nd.gaussian_filter1d(np.interp(at, *zip(*knots)), 22/STEP, mode="wrap")
# Parabolic cap joining two grades. Round the feet over 24-34 m to keep
# positive curvature low even at 120 km/h. Speeds are for the unloaded crest.
jumps = []
for c, grade, span in [(604,.094,48), (884,.104,54), (1266,.096,46), (1772,.097,48),
                       (2288,.104,54), (3220,.101,54), (3550,.095,48)]:
    i = int(c/STEP)
    assert np.max(abs(kap[i-8:i+31])) < .01
    d = abs(at-c)
    foot = 6. + grade/.0045
    ramp = grade*np.minimum(np.clip(d/4., 0, 1), np.clip((span-d)/foot, 0, 1))
    g = -np.sign(at-c)*ramp
    lip = np.cumsum(g)*STEP - g*STEP*.5
    prof += lip
    jumps.append(c)
    curvature = (2*prof[i]-prof[i-1]-prof[i+1])/STEP**2
    print("jump s=%d rise %.2f m, crest y %.2f m, light at %.1f km/h" %
          (c, lip[i], prof[i], 3.6*np.sqrt(9.81/curvature)))

for start in (962, 3830):
    u = np.clip((at-start)/108, 0, 1)
    prof += .094*np.sin(6*np.pi*u)*np.sin(np.pi*u)**2
gr = np.diff(np.r_[prof,prof[:1]])/STEP
vc = (gr-np.roll(gr,1))/STEP
print("grade %.3f, compression %.4f/m at %d" % (max(abs(gr)), max(vc), at[vc.argmax()]))
assert max(abs(gr)) < .26 and max(vc) < .007
bank = nd.gaussian_filter1d(np.clip(kap*5., -.11, .11), 5, mode="wrap")

# Place the heads of crescents in world space. Their horns can wrap a bend
# or run across the saddle between two roads. Negative heights are deflation
# hollows. Keep their floors irregular, with smaller dunes at the margins.
def crescent(s, offset, height, width):
    i = int(s/STEP)
    x, z = P[i]+SIDE[i]*offset
    area = np.s_[max(0,int((z-Z0-160)/CELL)):int((z-Z0+160)/CELL)+1,
                 max(0,int((x-X0-160)/CELL)):int((x-X0+160)/CELL)+1]
    u = d1[area] - (x*wind[0]+z*wind[1])
    v = (d2[area] - (-x*wind[1]+z*wind[0]))/width
    taper = np.maximum(0, 1-v*v)
    if height > 0:
        crest = u - .36*width*v*v
        rise = height*taper - np.maximum(-.31*crest, .58*crest)
        target = prof[i] + DUNE_HEIGHT*rise + .26*small[area]
        strength = ease(taper*3)*ease((rise+6)/9)
        base[area] += field[area]*strength*np.maximum(target-base[area],0)
    else:
        strength = ease(taper-(u/68)**2)
        target = prof[i]+height*DUNE_HEIGHT + .68*small[area]
        base[area] += field[area]*strength*np.minimum(target-base[area],0)

for head in [(185,51,17,68), (430,67,23,81), (744,-55,18,57), (814,49,-8,76),
             (988,-61,21,68), (1120,-42,14,54), (1184,61,22,86),
             (1408,49,-10,67), (1460,-69,25,92), (1530,46,15,57), (1664,-51,21,77),
             (1912,52,-11,62), (2026,-54,20,80), (2170,65,24,69),
             (2384,-54,19,62), (2502,50,-8,57), (2596,-65,23,78),
             (2736,-72,25,83), (2780,46,15,56), (2910,53,-8,71),
             (3026,-62,23,79), (3110,52,19,71), (3342,-44,-9,64),
             (3418,60,22,75), (3652,-68,25,82), (3798,45,16,56),
             (3936,-51,-8,76), (4058,-66,22,80), (4218,44,15,64),
             (4420,-55,18,63), (4580,53,20,74), (4750,-65,21,78)]:
    crescent(*head)

# Project onto the local tangent instead of snapping to a sampled station.
# Half-metre station quantisation used to induce little steps on every climb.
tree = cKDTree(P)
dist, who = tree.query(np.stack([gx, gz], -1))
dx, dz = gx-P[who,0], gz-P[who,1]
along = np.clip((dx*T[who,0] + dz*T[who,1])/STEP, -.5, .5)
station = (who + along) % n
lat = np.clip(dx*SIDE[who,0] + dz*SIDE[who,1], -60, 60)
lat = np.where(dist > 30, np.copysign(np.minimum(dist,60),lat), lat)
al = abs(lat)
def follow(a):
    return nd.map_coordinates(a, [station], order=1, mode="grid-wrap")
hp, bk = follow(prof), follow(bank)
road = hp - bk*np.clip(lat, -8, 8)
# Both rows of tents and the parked trucks sit on the start apron.
apron = np.maximum(abs(gx-P[0,0]-7)-94, abs(gz-P[0,1]+19)-61)
plaza = 1-ease(apron/48)
h = base + (prof[0]-base)*plaza
# Leave more space to recover for 60 m after each lip and on bend exits.
landing = np.zeros(n)
for c in jumps:
    landing = np.maximum(landing,ease((at-c+22)/20)*ease((c+82-at)/22))
outside = ease((-np.sign(lat)*follow(kap)-.006)/.007)
recover = np.maximum(follow(landing),outside)
blend = ease((al-8-6*recover)/(15+16*recover))
h = road + (h-road)*blend
# Leave the left sightline down to the Indus open. Preserve the real bank.
bluff = np.interp(station*STEP,[220,280,675,730],[0,1,1,0]) * (lat < 0)
drop = np.interp(station*STEP,[390,464,645,700],[.036,.32,.32,.10])
cut = hp-drop*np.maximum(dist-9,0)
h += np.minimum(cut-h,0)*bluff*ease((dist-8)/10)*(1-ease((dist-94)/78))*ease(shore/26)

# Upper and lower grade envelopes propagated out from the fixed carriageway.
# Eight neighbour distances, in both sweep directions. A tighter shoulder limit
# leaves headroom for the diagonal of a 2 m ground triangle and the road bank.
fixed = al < 7.5
# Keep a long cut from reading as a pair of parallel embankments.
limit = .314-.046*ease(.58-.21*small)-.125*recover*(1-ease((al-16)/14))
step = CELL*(limit + (.598-limit)*ease((al-34)/15))
def envelope(seed):
    out = seed.copy()
    for view, cost in [(out,step), (out[::-1],step[::-1]), (out.T,step.T), (out.T[::-1],step.T[::-1])]:
        for j in range(1,N):
            row, prev, w = view[j], view[j-1], cost[j]
            np.minimum(row, prev+w, out=row)
            np.minimum(row[1:], prev[:-1]+1.414*w[1:], out=row[1:])
            np.minimum(row[:-1], prev[1:]+1.414*w[:-1], out=row[:-1])
    return out
upper = envelope(np.where(fixed,road,np.inf))
lower = -envelope(np.where(fixed,-road,np.inf))
h = np.clip(h,lower,upper)
# Cut and fill equally at sharp joins and remove spikes left by crossing
# the nearest-station boundary between two adjacent sections of the track.
h = .5*(envelope(h)-envelope(-h))
h = np.clip(h,lower,upper)
smoothed = nd.gaussian_filter(h, 1.65/CELL)
h += (smoothed-h)*ease((al-7.5)/5)*(1-ease((al-24)/20)*.86)
h = np.where(fixed,road,h)
# Do not disturb the coarse join, water or bank. The real bluff is steep.
keep = ease((rim-48)/86)*ease((shore-24)/46)
h = smooth + (h-smooth)*np.maximum(keep,1-ease((al-9)/13))
h = (tri*(1-k)+h*k).astype(np.float32)

def triangle_grade(a):
    return np.hypot(a[1:,:-1]-a[:-1,:-1],a[:-1,1:]-a[:-1,:-1])/CELL
# Enforce the limit on the actual two triangles, including the join between
# nearby straights. Move the three corners along the gradient of the excess
# slope. Fixed vertices get no share, so the bank and racing line stay exact.
shoulder = ((al<32) & (bluff == 0))[:-1,:-1]
cap = np.where(shoulder, .389, np.where(keep[:-1,:-1]>.99,.678,np.inf)).astype(np.float32)
free = ~fixed
def project(a, move, bound):
    grade = triangle_grade(a)
    i, j = np.where(grade > bound)
    if not i.size:
        return
    dx = a[i,j+1]-a[i,j]
    dz = a[i+1,j]-a[i,j]
    centre = -(dx+dz)*move[i,j]
    dx *= move[i,j+1]
    dz *= move[i+1,j]
    norm = grade[i,j]*CELL
    scale = .37*norm*(norm-bound[i,j]*CELL)/np.maximum(.00001,centre**2+dx**2+dz**2)
    a[i,j] -= scale*centre
    a[i,j+1] -= scale*dx
    a[i+1,j] -= scale*dz

def limit_grades(h, free, cap):
    for iteration in range(160):
        project(h,free,cap)
        project(h[::-1,::-1],free[::-1,::-1],cap[::-1,::-1])
        if iteration%8 == 7:
            grade = np.maximum(triangle_grade(h),triangle_grade(h[::-1,::-1])[::-1,::-1])
            if np.max(grade-cap) < .011:
                break

limit_grades(h,free,cap)

# The rows in event.gd stand 14.3..17.5 m out, behind the rail at 11.6 m.
# Station, side, gentle slope away from the road. A shallow rake on the high
# side keeps the back row visible. Fill hollows just below the road edge.
for s, side, rake in [(440,1,.09), (2230,1,-.025), (2480,1,-.025), (2720,-1,.09),
                      (2880,1,-.025), (4180,1,.09), (4270,1,.09), (4430,-1,.09)]:
    x, z = ((P[int(s/STEP)]-[X0,Z0])/CELL).astype(int)
    r = int(88/CELL)
    area = np.s_[z-r:z+r+1,x-r:x+r+1]
    d = lat[area]*side
    along = abs(station[area]*STEP-s)
    weight = ease((32-along)/22)*ease((46-d)/24)*ease((d-7.5)/2)
    bench = hp[area]-bk[area]*side*7.5 + rake*(d-7.5)
    h[area] += weight*(bench-h[area])
    # Only the new join needs another relaxation pass.
    limit_grades(h[area],free[area],cap[z-r:z+r,x-r:x+r])

grade = np.maximum(triangle_grade(h),triangle_grade(h[::-1,::-1])[::-1,::-1])
print("steepest shoulder %.2f degrees" % np.degrees(np.arctan(grade[shoulder].max())))
assert grade[shoulder].max() < np.tan(np.radians(22))
assert np.array_equal(h[fixed], road[fixed].astype(np.float32))
for s in [1400,2700,3000]:
    stations = np.arange(s,s+100,4)//2
    for side in [-1,1]:
        pts = P[stations,None,:]+SIDE[stations,None,:]*side*np.arange(14,83,2)[None,:,None]
        heights = sample(h,pts.reshape(-1,2)).reshape(len(stations),-1)-prof[stations,None]
        print("s=%d side %+d ground relative to road %.1f..%.1f m" % (s,side,heights.min(),heights.max()))

def visibility(h):
    # Same late October path as GameSky. March on the dominant grid axis,
    # interpolating the other axis. A distant blocker casts a softer shadow.
    ha = (DAY-12)*np.pi/12
    lat, decl = .6160, -.2007
    up = np.sin(lat)*np.sin(decl)+np.cos(lat)*np.cos(decl)*np.cos(ha)
    east = -np.cos(decl)*np.sin(ha)
    south = np.sin(lat)*np.cos(decl)*np.cos(ha)-np.cos(lat)*np.sin(decl)
    if up < .03:
        return np.ones_like(h)
    scale = max(abs(east),abs(south))
    shade = np.zeros_like(h)
    for m in range(1,int(270*scale/CELL)+1):
        x, z = m*east/scale, m*south/scale
        i, j = int(np.floor(z)), int(np.floor(x))
        a, b = z-i, x-j
        y0, y1 = max(0,-i), min(N,N-1-i)
        x0, x1 = max(0,-j), min(N,N-1-j)
        area = np.s_[y0:y1,x0:x1]
        def tap(r,c):
            return h[y0+i+r:y1+i+r,x0+j+c:x1+j+c]
        block = ((1-a)*(1-b)*tap(0,0) + a*(1-b)*tap(1,0)
                 + (1-a)*b*tap(0,1) + a*b*tap(1,1))
        d = m*CELL/scale
        occlusion = (block-h[area]-d*up-.12)/(.32+.027*d)
        np.maximum(shade[area],occlusion,out=shade[area])
    return 1-nd.gaussian_filter(ease(shade), 1.05/CELL)

ny, nx = np.gradient(h, CELL)
l_ = np.sqrt(nx*nx+ny*ny+1)
sun = visibility(h)
print('clear sky, fraction of shaded grid', round(float((sun < .5).mean()),3))
# A triangular wave in station metres has no wrap seam when bilinearly
# filtered. Reserve alpha here only under pavement + its filtering margin.
# Gravel collects on hollow floors, not along the whole base of a slip face.
relief = h-nd.gaussian_filter(h,16/CELL)
sand = np.clip(.80 + .17*noise(27) + relief*.154 + .45*np.hypot(nx,ny), .035, 1)
phase = abs((station*STEP+25)%50-25)
kind = np.where(al<10, .02+.96*phase/25, sand)
surf = np.stack([.5-.5*nx/l_, .5-.5*ny/l_, sun, kind], -1)
surface = (np.clip(surf,0,1)*255+.5).astype(np.uint8)
Image.fromarray(surface).save(W / "rally_surface.png")
# Same blue bytes for World.sun_at without a WebGL texture readback.
(W / "rally_sun.bin").write_bytes(zlib.compress(surface[:,:,2].tobytes(), 9))
(W / "rally_height.bin").write_bytes(zlib.compress(h.tobytes(), 9))
(W / "rally_mask.bin").write_bytes(zlib.compress(lat.astype(np.float16).tobytes(), 9))
pts = np.stack([P[:, 0], sample(h, P), P[:, 1]], 1); cps = [round(c * LENGTH / 10) for c in range(10)]
json.dump({"x0": X0, "z0": Z0, "size": SIZE, "cell": CELL, "n": N, "length": LENGTH, "step": STEP, "half_width": HALF_W, "checkpoints": cps, "points": np.round(pts, 3).tolist(), "curvature": np.round(kap, 5).tolist(), "jumps": jumps, "sand": np.round(f, 2).tolist()}, open(W / "rally.json", "w"))
gr = np.diff(np.r_[prof, prof[:1]]) / STEP; print("grade max %.2f  height %.0f..%.0f  tightest radius %.0f m  over water %d  steepest ground %.2f" % (np.abs(gr).max(), prof.min(), prof.max(), 1 / np.abs(kap).max(), (sample(water, P) > .05).sum(), np.hypot(*np.gradient(h, CELL)).max()))
print("own-track gap min %.0f m" % min(np.hypot(*(P[i] - P[(i + np.arange(60, n - 60)) % n]).T).min() for i in range(0, n, 10)))
dy, dx = np.gradient(h, CELL); sh = np.clip(.55 + .9 * (-dx - .6 * dy), .05, 1.1)[..., None]; im = np.array([200, 178, 140]) * sh; im[water > .4] = (40, 110, 150); im[al < HALF_W] *= [1.15, .9, .7]
im = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)); d = ImageDraw.Draw(im)
for m in range(0, 5000, 250): x, z = P[int(m / STEP)]; d.text(((x - X0) / CELL + 6, (z - Z0) / CELL), str(m), fill=(200, 0, 0))
(R / "build").mkdir(exist_ok=True)
im.save(R / "build/track.png")
