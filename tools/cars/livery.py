"""Use --crews-only to rebuild just the event strips without re-encoding wear.jpg."""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

def crew_strips(event):
    # The standalone vehicle bake also runs without race or event sources.
    player="WAQAR AHMED"
    names=[player]
    if event:
        source=Path("game/race/rival.gd").read_text(encoding="utf-8")
        rivals=json.loads(source.split("const NAMES :=",1)[1].splitlines()[0])
        assert len(rivals)==len(set(rivals))==5
        names=["",*rivals,player]
    # Same horizontal scale for every driver. The player's Q has a descender,
    # so keep the baseline and crop offsets as well as the cap height.
    font=ImageFont.truetype("game/fonts/Plex.ttf",96)
    def lettering(name):
        mask=Image.new("L",(1200,140))
        ImageDraw.Draw(mask).text((600,70),name,font=font,anchor="mm",fill=255,stroke_width=2)
        return mask
    box=lettering(player).getbbox()
    # 16 px guards above and below every strip through mip 4.
    atlas=Image.new("RGB",(768,128*len(names)),"#161e25")
    for row,name in enumerate(names):
        strip=Image.new("RGB",(768,96),"#161e25")
        ImageDraw.Draw(strip).rounded_rectangle((3,3,764,92),radius=5,outline="#d0b477",width=3)
        mask=lettering(name.upper())
        if name:
            l,t,r,b=mask.getbbox()
            assert l>=box[0] and t>=box[1] and r<=box[2] and b<=box[3],name
        letters=mask.crop(box).resize((718,69),Image.LANCZOS)
        strip.paste("#fff4d6",(25,12,743,81),letters)
        atlas.paste(strip,(0,row*128+16))
    if event:
        atlas.save("game/event/crews.png",optimize=True)
    return strip

strip=crew_strips("--crews-only" in sys.argv)
if "--crews-only" in sys.argv:
    sys.exit(0)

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
im.paste(strip,(0,640))
im.save(F,quality=92,subsampling=0)
