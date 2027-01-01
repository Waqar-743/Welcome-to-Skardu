"""Colab, project root. python tools/look/bake.py. Installs only art in /content/look/."""
from pathlib import Path
from zipfile import ZipFile
from xml.etree import ElementTree as ET
from io import BytesIO
import json, sys

import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw, ImageFont, ImageOps
import cairosvg
sys.path.insert(0, 'tools/ui')
import icons

ROOT = Path('/content/look/game')
ART = Path('tools/look/source')
LAND = ROOT/'maps/deosai'
EVENT = ROOT/'event/deosai'
UI = ROOT/'ui/maps'
for folder in (LAND, EVENT, UI):
    folder.mkdir(parents=True, exist_ok=True)

def save(im, path, **opts):
    im.save(path, **opts)
    config = """[remap]
importer="texture"
type="CompressedTexture2D"

[params]
compress/mode=0
mipmaps/generate=true
detect_3d/compress_to=0
"""
    if 'ui' in path.parts:
        config = config.replace('generate=true','generate=false')
    path.with_name(path.name+'.import').write_text(config)
    print(path, im.size, path.stat().st_size)

def blend_edges(buf, border, axis):
    v = np.swapaxes(buf, axis, 0)
    w = np.linspace(0, 1, border).reshape((-1,)+(1,)*(v.ndim-1))
    w = w*w*(3-2*w)
    return np.swapaxes(np.concatenate((v[border:-border], v[-border:]*(1-w)+v[:border]*w)), axis, 0)

def textures():
    tiles = []
    source = Image.open(ART/'tex.png').convert('L')
    for x,y in [(0,0),(627,0),(0,627),(627,627)]:
        tile = source.crop((x+6,y+6,x+621,y+621))
        a = np.array(tile,dtype=float)
        a -= gaussian_filter(a,34)*.73
        for axis in (0,1):
            a = blend_edges(a,77,axis)
        a = np.asarray(Image.fromarray(a.astype('f')).resize((512,512)),float)
        tiles.append((a-a.mean())/a.std())
    green, straw, grit, stone = tiles
    def encode(*channels):
        return Image.fromarray(np.clip(np.stack(channels,-1)*41.+127.5,0,255).astype('uint8'))
    # The 2m track sample stores mean-normalised grey with signed derivatives in G,B.
    low = gaussian_filter(grit,1.17,mode='wrap')
    dx,dz = [np.roll(low,1,i)-np.roll(low,-1,i) for i in (1,0)]
    save(encode(grit,dx*1.53,dz*1.53),LAND/'gravel.png')
    save(encode(green,straw,stone),LAND/'drift.png')
    sky = np.asarray(Image.open(ART/'cloud.png').convert('RGB'),float)
    sky = blend_edges(sky,124,1)
    save(Image.fromarray(sky.astype('uint8')),LAND/'cumulus.webp',quality=95)

def cell(name,box):
    tile = Image.open(ART/(name+'.png')).crop(box).convert('RGBA')
    alpha = tile.getchannel(3)
    print(name, box, alpha.getextrema(), round(np.mean(np.array(alpha)>130),3))
    assert alpha.getextrema()[0]<95
    tile.putalpha(alpha.point(lambda v:(v-120)*3+116))
    return tile.crop(alpha.point(lambda v:255 if v>150 else 0).getbbox())

def sprites():
    for name,n in [('leaves',384),('fauna',256)]:
        atlas = Image.new('RGBA',(2*n,2*n))
        for j in range(4):
            i,r = j%2,j//2
            k = 553 if name=='fauna' and r==0 else 627
            box = (i*k,r*627,k if i==0 else 1254,(r+1)*627)
            t = cell(name,box)
            t = t.resize((n-10,n-10),Image.Resampling.LANCZOS)
            atlas.paste(t,(i*n+5,r*n+5))
        save(atlas,LAND/(name+'.webp'),quality=89)
    crowd = Image.open('game/event/crowd.webp').convert('RGBA').resize((1440,1440),Image.Resampling.LANCZOS)
    xs = [0,309,489,745,958,1235,1536]
    for r in range(2):
        for i in range(6):
            t = cell('coats',(xs[i],r*508,xs[i+1],508 if not r else 1024))
            t = ImageOps.contain(t,(230,234),Image.Resampling.LANCZOS)
            x,y = 240*i,720*r
            crowd.paste((0,0,0,0),(x,y,x+240,y+240))
            crowd.paste(t,(x+120-t.width//2,y+237-t.height))
    save(crowd,EVENT/'crowd.webp',quality=88)
    crowd.resize((720,720)).save('/content/coats.png')

def text(im,xy,line,size,ink,urdu=False):
    font = ImageFont.truetype('tools/event/input/'+('Naskh' if urdu else 'Plex')+'.ttf',size)
    assert ImageFont.core.HAVE_RAQM, 'install Pillow with libraqm'
    d = ImageDraw.Draw(im)
    a,b,c,e = d.textbbox((0,0),line,font=font)
    d.text((xy[0]-(c+a)/2,xy[1]-(e+b)/2),line,font=font,fill=ink,stroke_width=1 if urdu else 0)

def lettermarks():
    icons.ART = Path('tools/look/icons')
    screen = Image.new('RGB',(960,630),'#101921')
    for i,path in enumerate(sorted(icons.ART.glob('*.svg'))):
        symbol = icons.render(path.stem)
        save(symbol,UI/('icon_'+path.stem+'.webp'),lossless=True,exact=True)
        screen.paste(symbol,(i*158+10,480),symbol)
    original = ET.parse('game/ui/wordmark.svg').getroot()
    letters = {k:p.get('d') for k,p in zip('SARFARANGA',original[0])}
    letters.update(P="M0 0H29L36 7V34L29 41H13V64H0ZM13 11V30H23V11Z",
                   L="M0 0H13V52H31V64H0Z",D="M0 0H27L36 9V55L27 64H0ZM13 11V53H23V11Z",
                   E="M0 0H34V11H13V26H30V37H13V53H34V64H0Z",
                   O="M8 0H30L38 8V56L30 64H8L0 56V8ZM13 11V53H25V11Z",I="M0 0H14V64H0Z")
    for r,(id,ur) in enumerate([('sarfaranga','سرفرنگہ'),('deosai','میدان دیوسائی')]):
        mark = Image.new('RGBA',(960,240))
        x,paths = 12,[]
        for letter in ('DEOSAI PLAINS' if id=='deosai' else id.upper()):
            if letter==' ':
                x += 18
                continue
            paths.append(f'<path transform="translate({x} 0)" d="{letters[letter]}"/>')
            x += dict(I=14,O=38,A=38,N=37,D=36).get(letter,35)+6
        width = min(952,int((x-6)*2.08))
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="133" viewBox="0 0 {x-6} 64"><g fill="#fff5dd" fill-rule="evenodd" transform="skewX(-10)">{"".join(paths)}</g></svg>'
        en = Image.open(BytesIO(cairosvg.svg2png(bytestring=svg.encode())))
        mark.paste(en,(0,3))
        text(mark,(width/2,187),ur,78,'#ffa54e',True)
        save(mark,UI/('title_'+id+'.webp'),lossless=True)
        screen.paste(mark,(0,r*240),mark)
    screen.save('/content/icons.png')

def banners():
    sheet = Image.new('RGB',(1024,3072))
    labels = [('DEOSAI RALLY','دیوسائی ریلی'),('CHECK POST','چیک پوسٹ'),
              ('SHEOSAR LAKE','شیوسر جھیل'),('HIGH PLAINS','بلند میدان'),
              ('SKARDU','سکردو'),('BALTISTAN','بلتستان'),
              ('DEOSAI','دیوسائی'),('WILD MEADOWS','سبزہ زار'),('SLOW DOWN','آہستہ چلیں')]
    colors = ['#114c55','#384b31','#9b391f','#254862','#873630','#997031','#334f42','#813621','#4a3938']
    paper,gold = '#ffefcb','#ffae47'
    for j,(en,ur) in enumerate(labels):
        tile = Image.new('RGB',(1024,256),colors[j])
        d = ImageDraw.Draw(tile)
        for y,h in [(13,1),(243,-1)]:
            d.line((0,y,1024,y),gold,width=4)
            for x in range(0,1024,44):
                d.polygon([(x+4,y+5*h),(x+20,y+18*h),(x+36,y+5*h)],paper)
        for side in [0,782]:
            d.polygon([(side+20,181),(side+80,99),(side+106,129),(side+146,73),(side+218,181)],gold)
            d.polygon([(side+114,119),(side+146,73),(side+183,124),(side+143,105),(side+136,127)],paper)
            for y in [189,201]:
                d.line((side+53,y,side+196,y),paper,width=4)
        text(tile,(512,86),en,67,paper)
        text(tile,(512,170),ur,74,gold,True)
        sheet.paste(tile,(0,256*j))
    for i in range(12):
        tile = Image.new('RGB',(256,256),'#d9521b' if not i else '#155060')
        d = ImageDraw.Draw(tile)
        d.line([(30,175),(128,222),(226,175)],paper,width=21)
        if i:
            text(tile,(128,93),f'{i:02d}',153,paper)
        else:
            d.line([(30,70),(128,117),(226,70)],paper,width=26)
        sheet.paste(tile,(256*(i%4),2304+i//4*256))
    save(sheet,EVENT/'signs.webp',quality=92)
    sheet.resize((400,1200)).save('/content/signs.png')

if __name__=='__main__':
    textures()
    lettermarks()
    banners()
    sprites()
    with ZipFile('/content/look.zip','w') as z:
        for path in ROOT.rglob('*'):
            if path.is_file():
                z.write(path,path.relative_to(ROOT.parent))
