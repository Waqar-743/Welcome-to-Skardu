"""Sink only the hidden mesh apron at the perimeter of a water patch."""
import numpy as np

def tuck(vertices, triangles, terrain):
    # Every exposed mesh edge is axis-aligned on the fine grid. Sample the
    # corners and every terrain break along the 16 m lake and 2 m stream edges.
    faces=triangles.reshape(-1,3)
    edges=np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]])
    pairs,counts=np.unique(np.sort(edges,axis=1),axis=0,return_counts=True)
    border=pairs[counts==1]
    a,b=vertices[border].transpose(1,0,2)
    assert np.all((a[:,0]==b[:,0])|(a[:,2]==b[:,2]))
    points=np.linspace(a,b,9)
    j=(points[:,:,0]-2816)*.5
    i=(points[:,:,2]+5120)*.5
    from scipy.ndimage import map_coordinates
    bed=map_coordinates(terrain,[i,j],order=1)
    excess=np.max(points[:,:,1]-bed,axis=0)+.04
    shift=np.zeros(len(vertices))
    for col in border.T:
        np.maximum.at(shift,col,excess)
    vertices[:,1]-=shift
    print('Tucked',np.count_nonzero(shift),'water rim vertices, max m',shift.max())

if __name__=='__main__':
    # Apply the same fix to an existing packed bake without changing any
    # of the road geometry, physics, masks or inlet heights.
    from pathlib import Path
    import json,zlib,struct,zipfile
    out=Path(__file__).resolve().parents[3]/'game/maps/deosai'
    terrain=np.frombuffer(zlib.decompress((out/'rally_height.bin').read_bytes()),'<f4').reshape(1537,1537)
    index=json.loads((out/'water_index.json').read_text())
    assert len(index)==1
    key=next(iter(index))
    raw=bytearray(zlib.decompress((out/'water.bin').read_bytes()))
    nv,ni=struct.unpack_from('<ii',raw)
    vertices=np.frombuffer(raw,'<f4',nv*3,offset=8).reshape(-1,3)
    indices=np.frombuffer(raw,'<i4',ni,offset=8+nv*16)
    tuck(vertices,indices,terrain)
    packed=zlib.compress(raw,9)
    (out/'water.bin').write_bytes(packed)
    index[key]=[0,len(packed),len(raw)]
    (out/'water_index.json').write_text(json.dumps(index))
    with zipfile.ZipFile('/content/shore.zip','w') as pack:
        for name in ['water.bin','water_index.json']:
            pack.write(out/name,'game/maps/deosai/'+name)
