"""Generate the seamless gravel detail. plants.py draws the plants."""
from math import sin, cos, pi
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

rng = Random(6184)
uniform = rng.uniform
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
