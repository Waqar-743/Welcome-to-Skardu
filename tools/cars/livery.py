"""Draws the livery lettering into the free corner of the vehicle atlas (x 512..1023, y 384..639). White on black, used as a mask."""
from PIL import Image, ImageDraw, ImageFont
F="game/vehicles/wear.jpg"
im=Image.open(F).convert("RGB")
dr=ImageDraw.Draw(im)
dr.rectangle((512,384,1023,639),"black")
def text(box,s,size):
    f=ImageFont.truetype("game/fonts/Plex.ttf",size)
    layer=Image.new("L",(2400,300))
    d=ImageDraw.Draw(layer)
    d.text((1200,150),s,font=f,fill=255,anchor="mm",stroke_width=3,stroke_fill=255)
    cut=layer.crop(layer.getbbox())
    # Lean the letters forward, then fit them to their cell.
    w,h=cut.size
    cut=cut.transform((w+h//4,h),Image.AFFINE,(1,.25,-h/4,0,1,0),Image.BICUBIC)
    x0,y0,x1,y1=box
    k=min((x1-x0-14)/cut.width,(y1-y0-14)/cut.height)
    cut=cut.resize((int(cut.width*k),int(cut.height*k)),Image.LANCZOS)
    im.paste("white",((x0+x1-cut.width)//2,(y0+y1-cut.height)//2),cut)
for i,name in enumerate(["KESAR","SHIGAR","BRALDU","KACHO"]):
    x,y=512+i%2*256,384+i//2*64
    text((x,y,x+256,y+64),name,150)
text((512,512,1024,576),"SARFARANGA  RALLY",130)
text((512,576,1024,640),"COLD  DESERT  STAGE",130)
im.save(F,quality=97,subsampling=0)
