"""Original scissor atlas. Grass seed heads, sea buckthorn and wormwood, leaf litter."""
from PIL import Image, ImageDraw
from math import sin,cos
from random import Random

rng=Random(74)
r=rng.uniform
im=Image.new("RGBA",(1024,1024))
d=ImageDraw.Draw(im)
def leaf(x,y,a,w,l,c):
    pts=[(x+u*l*cos(a)-v*w*sin(a),y+u*l*sin(a)+v*w*cos(a))
         for u,v in [(0,0),(.27,-1),(.58,-.77),(1,0),(.65,.67),(.32,1)]]
    d.polygon(pts,c)
    d.line([pts[0],pts[3]],tuple(int(v*.71) for v in c),max(1,int(w/17)))

for tile in range(4):
    ox,oy=(tile%2)*512,(tile//2)*512
    for i in range(117 if tile==0 else 17):
        x=ox+r(208,304)
        y=oy+504
        dx=r(-215,215)
        h=r(110,462)-abs(dx)*.37
        if tile==3: break
        if tile==0:
            c=rng.choice([(178,152,105),(147,131,78),(173,155,99),(98,95,59),(198,167,115)])
            pts=[(x+dx*(j/8)**1.5,y-h*j/8+abs(dx)*.36*(j/8)**3) for j in range(9)]
            for j in range(8): d.line(pts[j:j+2],c,max(2,6-j//2))
            u,v=pts[-1]
            if i%6==0:
                for j in range(8):
                    leaf(u+j*dx*.009,v-j*5,-1.57+(-1)**j*.48,3,14,(191,172,120))
        else:
            dx*=.88
            for j in range(7):
                nx=x+dx/7+r(-7,7)
                ny=y-h/7
                d.line((x,y,nx,ny),(91,81,68),7-j)
                side=(-1)**j
                u,v=nx+side*r(24,56),ny-r(20,48)
                d.line((nx,ny,u,v),(113,98,80),3)
                for k in range(6):
                    a=k/6
                    q,w=nx+(u-nx)*a,ny+(v-ny)*a
                    t=r(.72,1.19)
                    c=tuple(int(b*t) for b in ((118,142,85) if tile==2 else (123,148,55)))
                    leaf(q,w,-1.57+(-1)**k*r(.46,1.83),r(3,8),r(15,36),c)
                    if tile==1 and r(0,1)<.12: d.ellipse((q-4,w-4,q+4,w+4),(181,94,43))
                x,y=nx,ny
            if tile==2 and i%3!=0:
                # Small marigold and pink cosmos heads in the kitchen garden.
                petal=rng.choice([(239,136,28),(233,180,50),(226,91,142),(232,212,188)])
                for m in range(8):
                    a=m*.785
                    leaf(x,y,a,5,r(10,16),petal)
                d.ellipse((x-4,y-4,x+4,y+4),(215,140,16))
for i in range(8):
    x,y=r(602,940),r(610,926)
    leaf(x,y,r(0,6.28),r(26,41),r(64,83),rng.choice([(188,138,54),(163,126,55),(112,95,46),(191,161,73)]))
im.resize((512,512),Image.Resampling.LANCZOS).save("game/props/nature/cover.png")
