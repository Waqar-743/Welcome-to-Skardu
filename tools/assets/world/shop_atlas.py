"""Pack the shop interiors and paint the matching sign boards. python shop_atlas.py RENDER_DIR"""
import sys,urllib.request,os
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
d=sys.argv[1]; A=Image.new("RGB",(2048,2048))
for i in range(16): A.paste(Image.open(f"{d}/r{i}.png").convert("RGB").resize((512,512),Image.LANCZOS),((i%4)*512,(i//4)*512))
A.save("game/materials/interiors.webp",quality=88,method=6)
def g(u,p):
    if not os.path.exists(p): open(p,"wb").write(urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"asset-fetch/1.0"})).read())
g("https://github.com/google/fonts/raw/main/ofl/notonastaliqurdu/NotoNastaliqUrdu%5Bwght%5D.ttf",f"{d}/u.ttf"); g("https://github.com/google/fonts/raw/main/ofl/oswald/Oswald%5Bwght%5D.ttf",f"{d}/o.ttf")
T=[("KARAKORAM GENERAL STORE","قراقرم جنرل اسٹور"),("INDUS CLOTH HOUSE","انڈس کلاتھ ہاؤس"),("KHUBANI DRY FRUIT","خوبانی ڈرائی فروٹ"),("SINDHU TEA HOUSE","سندھو چائے خانہ"),("DEOSAI TRAVELS","دیوسائی ٹریولز"),("BALTI KITCHEN","بلتی کچن"),("NEW VALLEY MEDICAL STORE","نیو ویلی میڈیکل اسٹور"),("SHIGAR HARDWARE","شگر ہارڈویئر"),("SATPARA BAKERS","سدپارہ بیکرز"),("GILGIT AUTO WORKS","گلگت آٹو ورکس"),("POPLAR BOOK DEPOT","پاپلر بک ڈپو"),("SNOW LEOPARD CRAFTS","سنو لیپرڈ کرافٹس"),("KHAPLU SHAWLS","خپلو شال ہاؤس"),("APRICOT GUEST HOUSE","ایپریکاٹ گیسٹ ہاؤس"),("K2 MOBILE CENTRE","کے ٹو موبائل سینٹر"),("BALTISTAN TAILORS","بلتستان ٹیلرز")]
P=[((24,62,92),(222,214,192)),((134,38,30),(226,212,184)),((186,146,52),(74,20,14)),((30,80,58),(222,214,186)),((182,176,160),(26,54,96)),((84,32,40),(214,186,108)),((180,182,172),(22,88,58)),((38,40,44),(214,176,76))]
rng=np.random.default_rng(5); BW,BH=1216,256; o=Image.new("RGB",(2048,2048))      # a board is 3.04 x .64 m, stored in 1024 x 256
def fit(text,path,size,room,wght,**k):
    while True:
        f=ImageFont.truetype(path,size)
        try: f.set_variation_by_axes([wght])
        except Exception: pass
        b=f.getbbox(text,**k)
        if b[2]-b[0]<=room[0] and b[3]-b[1]<=room[1]: return f,b
        size-=2
for i,(e,u) in enumerate(T):
    bg,fg=P[(i*3+i//8)%8]; m=Image.new("RGB",(BW,BH),bg); q=ImageDraw.Draw(m); q.rectangle((9,9,BW-10,BH-10),outline=fg,width=5); ur=dict(direction="rtl",language="ur")
    f,b=fit(u,f"{d}/u.ttf",110,(BW-120,132),700,**ur); q.text((BW/2-(b[0]+b[2])/2,86-(b[1]+b[3])/2),u,font=f,fill=fg,**ur)
    f,b=fit(e,f"{d}/o.ttf",76,(BW-150,58),600); q.text((BW/2-(b[0]+b[2])/2,201-(b[1]+b[3])/2),e,font=f,fill=fg)
    a=np.asarray(m.resize((1024,256),Image.LANCZOS)).astype(float); n=np.asarray(Image.fromarray(np.uint8(rng.random((12,48))*255)).resize((1024,256),Image.BICUBIC))/255.
    k=np.clip(.03+n*.17+(np.linspace(0,1,256)[:,None]**4)*.2,0,.4)[...,None]; a=a*(1-k)+np.array([146,132,110.])*k; o.paste(Image.fromarray(np.uint8(np.clip(a,0,255))),((i%2)*1024,(i//2)*256))
o.save("game/materials/signs.png"); o.resize((1024,1024)).save(f"{d}/signs.jpg"); A.resize((1280,1280)).save(f"{d}/rooms.jpg")
