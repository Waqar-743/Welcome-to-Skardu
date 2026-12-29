from PIL import Image,ImageFont,ImageDraw
import os,glob
import sys
for d in ['ui','web','event','audio']:os.makedirs('out/'+d,exist_ok=True)
def read(key):return Image.open(glob.glob('input/exec-'+key+'*.png')[0])
people=read('5eb8').resize((1800,600))
sheet=Image.new("RGBA",(2048,600))
limits=[0,123,227,342,459,555,665,791,900]
for i in range(8):
 piece=people.crop((limits[i]*2,0,limits[i+1]*2,594))
 sheet.paste(piece,(i*256+128-piece.width//2,0))
sheet.save("out/event/crowd.webp",quality=90)
read('d80b').save('out/web/loading.jpg',quality=87)
read('d650').resize((256,256)).save('out/web/icon.png')
icons=read('b78f').resize((1200,1200))
for i,name in enumerate('weather_clear weather_rain weather_snow settings jeep pickup suv car camera gearbox ghost volume gold silver bronze stopwatch'.split()):
 x,y=i%4,i//4
 icons.crop(([0,322,612,899][x],[0,315,595,885][y],[322,612,899,1200][x],[315,595,885,1200][y])).resize((96,96)).save('out/ui/icon_'+name+'.webp',lossless=True)
for key,en,ur in [('tea','DUNE TEA','ٹیلہ چائے'),('gate','SARFARANGA RALLY','سرفرنگا ریلی'),('wool','SNOW WOOL','برف اون')]:
 im=read('3846').resize((1024,320))
 d=ImageDraw.Draw(im)
 for line,font,size,y in [(en,'Plex',62,115),(ur,'Naskh',76,209)]:
  if font=="Naskh" and not ImageFont.core.HAVE_RAQM:
   import uharfbuzz as hb,freetype
   file='input/Naskh.ttf'
   face=freetype.Face(file)
   face.set_pixel_sizes(0,size)
   ff=hb.Font(hb.Face(open(file,'rb').read()))
   ff.scale=(size*64,size*64)
   buf=hb.Buffer()
   buf.add_str(line)
   buf.guess_segment_properties()
   hb.shape(ff,buf)
   x=622-sum(p.x_advance for p in buf.glyph_positions)/128
   for info,p in zip(buf.glyph_infos,buf.glyph_positions):
    face.load_glyph(info.codepoint,freetype.FT_LOAD_RENDER)
    glyph=face.glyph
    b=glyph.bitmap
    if b.width:
     mask=Image.frombytes("L",(b.width,b.rows),bytes(b.buffer))
     im.paste('#143942',(round(x+p.x_offset/64)+glyph.bitmap_left,round(y+18-p.y_offset/64)-glyph.bitmap_top,round(x+p.x_offset/64)+glyph.bitmap_left+b.width,round(y+18-p.y_offset/64)-glyph.bitmap_top+b.rows),mask)
    x+=p.x_advance/64
   continue
  d.text((622,y),line,font=ImageFont.truetype('input/'+font+'.ttf',size),anchor='mm',fill='#143942',stroke_width=1)
 im.save('out/event/'+key+'.webp',quality=90)
if '--images' in sys.argv:sys.exit()
import numpy as np,subprocess as sp
from scipy.signal import butter,sosfilt
def save(name,a,s=24000):
 n=min(len(a)//4,1000)
 a[:n]*=np.linspace(0,1,n)
 a[-n:]*=np.linspace(1,0,n)
 sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(s),'-i','-','-c:a','libvorbis','out/audio/'+name+'.ogg'],input=(a/np.abs(a).max()*.86).astype('f').tobytes(),check=True)
for name in ['crowd','theme']:
 s=48000
 a=np.fromfile('input/'+name+'.wav',dtype='<i2',offset=44).reshape(-1,2)
 a=a.mean(axis=1)
 if name=='crowd':
  save('murmur',a[:5*s],s)
  a=a[7*s:]
 save(name,a,s)
rng=np.random.default_rng(45)
t=np.arange(240000)/24000
for name,lo,hi in [('wind',75,410),('snow',110,1100),('river',250,4200),('rain',800,9500),('flags',110,1650)]:
 a=sosfilt(butter(3,[lo,hi],fs=24000,btype='bandpass',output='sos'),rng.normal(size=len(t)))
 a*=.65+.24*np.sin(t*2)+.1*np.sin(t*6)
 if name=='flags':a*=np.maximum(0,np.sin(t*3)*np.sin(t*46))**3
 if name=='rain':a*=1+3*(rng.random(len(t))<.004)
 save(name,a)
for name,f in [('beep',660),('go',990)]:save(name,np.sin(t[:5000]*6.283*f))
if "--pack" in sys.argv:sys.exit()
try:exec(open('voices.py').read().replace("'out/'","'out/audio/'"))
except Exception as e:print(e)

