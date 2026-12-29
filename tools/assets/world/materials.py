"""Poly Haven (CC0) scans -> two 16-layer strips: colour, and normal.xy + occlusion."""
import json,urllib.request,io,numpy as np
from PIL import Image
UA={"User-Agent":"asset-fetch/1.0"}; g=lambda u:urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=90).read()
L=["rocks_ground_01","forrest_ground_01","aerial_beach_01","rock_face_03","gray_rocks","dry_ground_rocks","white_rough_plaster","concrete_wall_007","rough_plasterbrick_05","broken_wall","rough_block_wall","concrete_floor_02","asphalt_02","castle_wall_slates","weathered_brown_planks","worn_corrugated_iron"]
S=1024; C=Image.new("RGB",(S,S*16)); N=Image.new("RGB",(S,S*16)); info=[]
def pick(f,keys):
    for k in f:
        if k.lower() in keys: return f[k]
for i,n in enumerate(L):
    f=json.loads(g(f"https://api.polyhaven.com/files/{n}"))
    im=lambda keys: Image.open(io.BytesIO(g((lambda r:(r.get("jpg") or r["png"])["url"])(pick(f,keys)["2k"])))).convert("RGB").resize((S,S),Image.LANCZOS)
    c=im(("diffuse","col_01","diff_png","color","col_1","diff")); nn=np.asarray(im(("nor_gl",))).copy()
    try: ao=np.asarray(im(("ao","arm")))[:,:,0]
    except Exception: ao=np.full((S,S),255,np.uint8)
    a=np.asarray(c).astype(float); low=np.asarray(c.resize((4,4),Image.BOX).resize((S,S),Image.BICUBIC)).astype(float)   # flatten large blotches so tiling does not show
    a=np.clip(a*(1+(a.mean((0,1))/np.maximum(low,8)-1)*.7),0,255).astype(np.uint8)
    C.paste(Image.fromarray(a),(0,S*i)); nn[:,:,2]=ao; N.paste(Image.fromarray(nn),(0,S*i)); lin=((a/255.)**2.2).mean((0,1)); info.append(dict(name=n,mean=[round(float(x),4) for x in lin])); print(i,n,info[-1]["mean"],ao.mean())
C.save("out/scan_color.png"); N.save("out/scan_normal.png"); json.dump(info,open("out/scan_info.json","w"),indent=1)
o=Image.new("RGB",(2048,1024)); [o.paste(C.crop((0,S*i,S,S*i+S)).resize((256,256)),(i%8*256,i//8*512)) or o.paste(N.crop((0,S*i,S,S*i+S)).resize((256,256)),(i%8*256,i//8*512+256)) for i in range(16)]; o.save("out/preview.jpg")
