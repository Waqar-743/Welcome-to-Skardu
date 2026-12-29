from PIL import Image
imgs=["jeep1","jeep2","jeep0","jeep3","wagon1","pickup1","compact1","jeep4"]
sheet=Image.new("RGB",(1280,1440))
for i,f in enumerate(imgs):
    sheet.paste(Image.open('/content/'+f+'.jpg').resize((640,360)),(640*(i%2),360*(i//2)))
sheet.save('/content/sheet.jpg',quality=91)
