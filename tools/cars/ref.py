"""Optional review sheet, kept outside the game on Colab."""
import requests,io
from PIL import Image
sheet=Image.new('RGB',(1040,640))
for i,url in enumerate(['https://i.dawn.com/primary/2022/10/634cb95162a2b.jpg','https://fcache1.pakwheels.com/original/4X/e/2/2/e223037846a01926850319d8d1c760dc04fd8e34.jpg','https://img.sbtjapan.com/dealercarphoto/DTK6943/0802177A20250704G00204.jpg?imwidth=640&v=1751672299','https://www.kingschariot.com/imagetag/662/8/f/Used-1995-Toyota-Land-Cruiser-80-SERIES-BEAUTIFUL%21-1706287264.jpg']):
    try:
        im=Image.open(io.BytesIO(requests.get(url,timeout=6).content))
        im.thumbnail((520,320))
        sheet.paste(im,(520*(i%2),320*(i//2)))
    except Exception: print('skip',i)
sheet.save('/content/ref.jpg')
