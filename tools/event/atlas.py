"""Run on sar-event after sync, from the project root."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageOps
import numpy as np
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

def label(im,line,px,base,ink,center=615):
    font=ImageFont.truetype(str(source/'Plex.ttf'),px)
    ImageDraw.Draw(im).text((center,base),line,font=font,anchor='ms',fill=ink,stroke_width=1)

cloth=read('0385')
signs=['SARFARANGA RALLY','RIDGE TYRES','DUNE TEA','VALLEY DRY FRUITS','IBEX WOOL',
       'PEAK GUEST HOUSE','SUMMIT FUEL','SPRING GUIDES','GLACIER SHILAJIT']
board=Image.new('RGB',(1024,12*256))
for i,en in enumerate(signs):
    y=i%4
    ys=[0,317,624,940,1254]
    base=cloth.crop((0,ys[y],1254,ys[y+1])).resize((1024,256))
    if i>3:
        hsv=np.array(base.convert('HSV'))
        hsv[:,:,0]+=np.uint8(21 if i<8 else 55)
        base=Image.fromarray(hsv,'HSV').convert('RGB')
    ink='#fff0ce' if y!=2 else '#291e12'
    size=min(103,int(71600/ImageFont.truetype(str(source/"Plex.ttf"),100).getlength(en)))
    label(base,en,size,128+size//3,ink)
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
