import sys
from PIL import Image
n=sys.argv[1:]; s=[Image.open(f'build/shots/{c}.png').convert('RGB').resize((960,540)) for c in n]; o=Image.new('RGB',(1920,540*((len(s)+1)//2)))
for k,i in enumerate(s): o.paste(i,((k%2)*960,(k//2)*540))
o.save('build/shots/sheet.jpg',quality=88)
