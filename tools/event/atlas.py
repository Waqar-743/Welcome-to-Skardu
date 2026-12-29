"""Run on sar-event after sync, from the project root."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
import numpy as np
import subprocess
source=Path('tools/event/input')
out=Path('game/event')
def read(key): return Image.open(next(source.glob('exec-'+key+'*.png')))

# Preserve transparent fringes. Trim against the opaque silhouette so feet all sit on y=316.
sheet=Image.new('RGBA',(1920,1920))
for view,token in enumerate(('d319','736c')):
    image=read(token)
    cuts=([0,298,515,769,1000,1255,1536],[0,379,708,1024]) if not view else ([0,218,396,619,809,1069,1254],[0,463,884,1254])
    for i in range(18):
        x,y=i%6,i//6
        xs,ys=cuts
        if view and y==1: xs=[0,218,396,619,809,1036,1254]
        if view and y==2: xs=[0,218,396,564,807,1028,1254]
        cell=image.crop((xs[x],ys[y],xs[x+1],ys[y+1]))
        alpha=cell.getchannel('A').point(lambda a:max(0,min(255,(a-128)*3)))
        cell.putalpha(alpha)
        mask=alpha.point(lambda a:255 if a>145 else 0)
        cell=cell.crop(mask.getbbox())
        fixed=ImageOps.contain(cell,(308,312),Image.Resampling.LANCZOS)
        sheet.paste(fixed,(320*x+160-fixed.width//2,320*(y+3*view)+316-fixed.height))
sheet.save(out/'crowd.webp',quality=89,method=5)
sheet.thumbnail((900,900))
sheet.save('/content/cutouts.png')

# HarfBuzz shapes the Urdu run before FreeType draws each glyph.
if not ImageFont.core.HAVE_RAQM:
    subprocess.check_call('pip install -q uharfbuzz freetype-py',shell=True)
    import uharfbuzz as hb, freetype
def label(im,line,px,base,ink,urdu=False,center=615):
    path=str(source/('Naskh.ttf' if urdu else 'Plex.ttf'))
    if ImageFont.core.HAVE_RAQM or not urdu:
        font=ImageFont.truetype(path,px)
        ImageDraw.Draw(im).text((center,base),line,font=font,anchor='ms',fill=ink,stroke_width=1)
        return
    face=freetype.Face(path)
    face.set_pixel_sizes(0,px)
    f=hb.Font(hb.Face(open(path,'rb').read()))
    f.scale=(px*64,px*64)
    b=hb.Buffer()
    b.add_str(line)
    b.guess_segment_properties()
    b.language='ur'
    hb.shape(f,b)
    x=center-sum(p.x_advance for p in b.glyph_positions)/128
    for info,p in zip(b.glyph_infos,b.glyph_positions):
        face.load_glyph(info.codepoint,freetype.FT_LOAD_RENDER)
        g=face.glyph
        bitmap=g.bitmap
        if bitmap.width:
            mask=Image.frombytes("L",(bitmap.width,bitmap.rows),bytes(bitmap.buffer))
            pos=round(x+p.x_offset/64)+g.bitmap_left,round(base-p.y_offset/64)-g.bitmap_top
            im.paste(Image.new('RGB',mask.size,ink),pos,mask)
        x+=p.x_advance/64

cloth=read('0385')
signs=[
 ('SARFARANGA RALLY','سرفرنگا ریلی'),
 ('RIDGE TYRES','ریج ٹائر'),
 ('DUNE TEA','ٹیلہ چائے'),
 ('VALLEY DRY FRUITS','وادی کے خشک میوے'),
 ('IBEX WOOL','آئی بیکس اون'),
 ('PEAK GUEST HOUSE','پیک گیسٹ ہاؤس'),
 ('SUMMIT FUEL','سمٹ فیول'),
 ('SPRING GUIDES','بہار گائیڈز'),
 ('GLACIER SHILAJIT','گلیشیئر سلاجیت')]
board=Image.new('RGB',(1024,12*256))
for i,(en,ur) in enumerate(signs):
    y=i%4
    ys=[0,317,624,940,1254]
    base=cloth.crop((0,ys[y],1254,ys[y+1])).resize((1024,256))
    if i>3:
        hsv=np.array(base.convert('HSV'))
        hsv[:,:,0]+=np.uint8(21 if i<8 else 55)
        base=Image.fromarray(hsv,'HSV').convert('RGB')
    ink='#fff0ce' if y!=2 else '#291e12'
    label(base,en,64,111,ink)
    label(base,ur,78,183,ink,True)
    board.paste(base,(0,256*i))
for i in range(12):
    tile=cloth.crop((311,364,532,580)).resize((256,256))
    if i>=10: tile=cloth.crop((310,684,541,880)).resize((256,256))
    d=ImageDraw.Draw(tile)
    if i<10:
        d.line((24,12,232,12),fill='#edb666',width=7)
        label(tile,'%02d'%i,140,156,'#fff2dc',center=128)
    d.line([(45,173),(128,218),(211,173)],fill='#fff2dc',width=18,joint='curve')
    board.paste(tile,(i%4*256,2304+i//4*256))
board.save(out/'signs.webp',quality=88)
board.resize((480,1440)).save('/content/signs.jpg',quality=92)
