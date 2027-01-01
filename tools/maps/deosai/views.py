"""Additional summit checks on the packed centreline, independent of camera range."""
from frame import *
rally = json.loads((OUT/'rally.json').read_text())
for station in (0,1000,2220,2340,2540,3084,4250,5150):
    x,y,z = rally['points'][station//2]
    for name,xyz in {
            'Nanga Parbat': (74.589243,35.238512,8126),
            'Chongra': (74.675418,35.322517,6830),
            'Rakhiot': (74.637425,35.258899,7070),
            'Rupal': (74.618833,35.148903,5642)}.items():
        result = sight(CX+x,CY-z,BASE+y+2,to_utm(*xyz[:2]),xyz[2])
        print(station,name,*result,'visible' if result[2]>result[3] else 'screened')
