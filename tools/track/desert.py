"""Generate the dry Sarfaranga plant atlas and seamless gravel detail on Colab."""
from math import sin, cos, pi
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

rng = Random(6184)
uniform = rng.uniform
size = 1024
atlas = Image.new("RGBA", (size*2, size*2))
for tile in range(4):
    canvas = Image.new("RGBA", (size,size))
    pen = ImageDraw.Draw(canvas)

    def twig(x,y,theta,length,width,order,tree):
        shade = uniform(.75,1.28)
        color = tuple(int(c*shade) for c in ((73,56,38) if tree else (112,87,49)))
        for i in range(4):
            theta += uniform(-.23,.19)
            nx,ny = x+length*.25*sin(theta), y-length*.25*cos(theta)
            radius = max(1,round(width*(1.-.115*i)))
            pen.line((x,y,nx,ny),color,radius)
            if radius >= 5:
                pen.line((x-radius*.32,y,nx-radius*.32,ny),(139,114,81),max(1,radius//5))
            x,y = nx,ny
            if i > 0 and order:
                angle = theta*.74+uniform(.24,.93)*rng.choice([-1,1])
                twig(x,y,angle,length*uniform(.42,.73),width*.54,order-1,tree)
            elif order == 0 and rng.random() < (.12 if tree else .47):
                r = uniform(1.4,4.1) if tree else uniform(3,10)
                pen.ellipse((x-r,y-r*1.6,x+r,y+r),rng.choice([(113,95,47),(170,145,83),(128,119,63),(92,83,47)]))

    if tile == 3:
        twig(512,1016,.19,438,38,6,True)
        twig(551,848,-.43,191,12,5,True)
    else:
        # Buckthorn, an open seed-head shrub and arching bunchgrass.
        count = [27,12,0][tile]
        for _ in range(count):
            a = uniform(-1.13,1.13)
            twig(510+uniform(-110,110),1010,a,uniform(181,373)*(1.-abs(a)*.17),
                 uniform(5,17),3 if tile==0 else 2,False)
        for j in range([80,45,230][tile]):
            x,y = uniform(382,642),1019
            angle = uniform(-.95,.95)
            length = uniform(117,594) if tile==2 else uniform(75,274)
            seed = rng.random()<.12
            if seed:
                angle *= .66
                length *= 1.38
            light = uniform(.41,1.05)
            for k in range(10):
                angle += (.078 if angle>0 else -.078)*(.3 if seed else 1.)
                nx,ny = x+length*.1*sin(angle),y-length*.1*cos(angle)
                color = tuple(int(c*light*(.67+.032*k)) for c in (226,190,115))
                pen.line((x,y,nx,ny),color, max(1,8-k))
                x,y = nx,ny
            if seed:
                pen.line((x,y,x+sin(angle)*47,y-cos(angle)*47),(177,145,88),10)

    # Fit even the windward twigs inside the frame, roots at the bottom.
    box = canvas.getbbox()
    plant = canvas.crop(box)
    plant = plant.resize((int(size*.96),int(size*.96)),Image.Resampling.LANCZOS)
    atlas.paste(plant,((tile%2)*size+20,(tile//2)*size+28))

out = Path("game/props/nature/scrub.png")
atlas.resize((1024,1024), Image.Resampling.LANCZOS).save(out)

# A 5.3 m patch with granite chips. Encode partly buried stones, contact and lit faces.
n = 2048
gravel = Image.new("L",(n,n),128)
pen = ImageDraw.Draw(gravel)
for j in range(5300):
    x,y = rng.randrange(n),rng.randrange(n)
    radius = 1.3 + 9*rng.random()**4
    angle = uniform(0,pi)
    pts = []
    for k in range(7):
        a = k*2*pi/7
        u,v = cos(a)*uniform(.7,1.2)*radius,sin(a)*uniform(.42,.84)*radius
        pts.append((u*cos(angle)-v*sin(angle), u*sin(angle)+v*cos(angle)))
    shade = rng.randint(51,139)
    for i in [x] + ([x+n] if x<18 else [x-n] if x>n-18 else []):
        for t in [y] + ([y+n] if y<18 else [y-n] if y>n-18 else []):
            pen.polygon([(i+dx+radius*.44,t+dy-radius*.26) for dx,dy in pts],52)
            pen.polygon([(i+dx,t+dy) for dx,dy in pts],shade)
            pen.polygon([(i+dx*.75-radius*.23,t+dy*.74+radius*.12) for dx,dy in pts],shade+60)
gravel.resize((1024,1024), Image.Resampling.LANCZOS).save("game/world_data/gravel.png")
