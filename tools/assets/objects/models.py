import bpy, random, json, sys
from mathutils import Vector as V, Matrix
from math import *
from pathlib import Path

random.seed(123)
r = random.uniform
bpy.ops.wm.read_factory_settings(use_empty=True)
from PIL import Image, ImageDraw
import numpy as np

rng = np.random.default_rng(86)
grain = rng.normal(226, 13, (256, 256))
for scale, amp in [(8, 9), (32, 8), (128, 5)]:
    grain += np.asarray(
        Image.fromarray(rng.normal(0, amp, (scale, scale)).astype("f")).resize(
            (256, 256)
        )
    )
wear = Image.fromarray(grain.clip(0, 255).astype("uint8")).convert("RGB")
draw = ImageDraw.Draw(wear)
for i in range(228):
    x, y = rng.integers(256, size=2)
    draw.line((x, y, x + rng.integers(1, 8), y + 1), fill=(171, 163, 152))
wear.save("build/wear.jpg", quality=85)
image = bpy.data.images.load(str(Path("build/wear.jpg").resolve()))
street = Path("game/props/street")
traffic = Path("game/props/traffic")
# Long split fibres and patches of chipped mineral paint.
def noise(w,h):
    return np.array(Image.fromarray(rng.standard_normal((h,w)).astype('f')).resize((512,512)))

fibres = noise(6,252)*14 + noise(18,106)*11 + noise(384,512)*8
old = np.array([197,192,186]) + fibres[:,:,None]
peel = noise(8,19)+noise(31,128)*.6+noise(216,380)*.4
old[peel>1.17] = np.array([117,157,165])+fibres[peel>1.17,None]
old[(peel>1.04)&(peel<=1.17)] *= .65
Image.fromarray(old.clip(20,255).astype('uint8')).save('build/plank.jpg',quality=91)
plank = bpy.data.images.load(str(Path('build/plank.jpg').resolve()))
items = {}
verts = []
faces = []
colors = []
metal = []
D = "222327"
K = "383532"
S = "b8b9b3"
W = "99938a"
P = "667368"
B = "8b4943"
G = "545e64"
A = "ded5bf"
L = "f7deab"
O = "dd842e"


def part(c, v, f):
    off = len(verts)
    for x, y, z in v:
        verts.append((x, -z, y))
        g = r(0.91, 1.08)
        colors.append([min(.7,g * (i / 255) ** 2.2) for i in bytes.fromhex(c)] + [1])
    for face in f:
        faces.append(tuple(i + off for i in face))
        metal.append(2 if c == G else int(c == S))


def loft(c, rings, cap=True):
    n = len(rings[0])
    m = len(rings)
    f = []
    for i in range(m - 1):
        for j in range(n):
            a = i * n + j
            b = i * n + (j + 1) % n
            f.append((a, b, b + n, a + n))
    if cap:
        f.extend([tuple(reversed(range(n))), tuple(range((m - 1) * n, m * n))])
    part(c, sum(rings, []), f)


def box(c, x, y, z, w, h, l, b=0, rot=0):
    u = w / 2
    v = l / 2
    t = h / 2
    b = min(b, u * 0.75, v * 0.75, t * 0.75)
    pts = (
        [(-u, -v), (-u, v), (u, v), (u, -v)]
        if not b
        else [
            (-u + b, -v),
            (-u, -v + b),
            (-u, v - b),
            (-u + b, v),
            (u - b, v),
            (u, v - b),
            (u, -v + b),
            (u - b, -v),
        ]
    )
    M = Matrix.Rotation(rot, 3, "X")
    loft(
        c,
        [
            [V((x, y, z)) + M @ V((i * k, j, a * k)) for i, a in pts]
            for j, k in (
                [(-t, 0.94), (-t + b, 1), (t - b, 1), (t, 0.94)]
                if b
                else [(-t, 1), (t, 1)]
            )
        ],
    )


def tube(c, a, b, h, n=8, k=None):
    a, b = V(a), V(b)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    loft(
        c,
        [
            [p + t * (u * cos(i * tau / n) + v * sin(i * tau / n)) for i in range(n)]
            for p, t in [(a, h), (b, h if k == None else k)]
        ],
    )


def cyl(c, x, y, z, h, t, n=10, k=None):
    tube(c, (x, y - h / 2, z), (x, y + h / 2, z), t, n, k)


def ball(c, x, y, z, w, h, l, n=10):
    loft(
        c,
        [
            [
                (
                    x + w * cos(a) * cos(tau * i / n),
                    y + h * sin(a),
                    z - l * cos(a) * sin(tau * i / n),
                )
                for i in range(n)
            ]
            for a in [(j / (n // 2) - 0.5) * 3.08 for j in range(n // 2 + 1)]
        ],
    )


def ring(c, x, y, z, R, t, n=28, m=6, width=1):
    loft(
        c,
        [
            [
                (
                    x - t * sin(a) * width,
                    y + (R + t * cos(a)) * cos(b),
                    z + (R + t * cos(a)) * sin(b),
                )
                for a in [tau * j / m for j in range(m)]
            ]
            for b in [i * tau / n for i in range(n + 1)]
        ],
        False,
    )


art_uv = {}
wood_uv = {}
def board(x,y,z,w,h,l,b=0,rot=0):
    start=len(verts)
    box(random.choice(["91877c","aba192","978f82","a39988"]),x,y,z,w,h,l,b,rot)
    main = [w,l,h].index(max(w,l,h))
    a, b = r(0,1), r(0,1)
    for i in range(start,len(verts)):
        q = verts[i]
        wood_uv[i] = (a+q[main]*.78,b+(sum(q)-q[main])*1.61)

def save(name, radius=0, dist=65, moving=False):
    if "--street-life" in sys.argv and name not in ("mountain","commuter","sedan","van","suv","radial","jeep_tire","bike_tire","tea_table","handcart","crates"):
        for a in [verts, faces, colors, metal, art_uv, wood_uv]:
            a.clear()
        return
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    attr = mesh.color_attributes.new(name="Color", type="FLOAT_COLOR", domain="POINT")
    for i, c in enumerate(colors):
        if name in ("mountain","van","sedan","suv","lorry"):
            x,z,h=verts[i]
            dust=max(0,min(.43,(.91-h)*r(.51,.92))) if abs(x)>.68 and max(c[:3])>.05 else 0
            c=[a*(1-dust)+b*dust for a,b in zip(c,[.21,.172,.138,1])]
        attr.data[i].color = c
    uv = mesh.uv_layers.new()
    for loop in mesh.loops:
        x, y, z = verts[loop.vertex_index]
        uv.data[loop.index].uv = art_uv.get(loop.vertex_index,wood_uv.get(loop.vertex_index,(x + y * 0.67, z + y * 0.41)))
    for i in range(1 + max(metal)):
        mat = bpy.data.materials.new("Brushed alloy" if i else "Weathered")
        mat.use_nodes = True
        nt = mat.node_tree
        bs = nt.nodes.get("Principled BSDF")
        bs.inputs["Roughness"].default_value = 0.36 if i else (.47 if name in ("mountain","van","sedan","suv","lorry") else .86)
        bs.inputs["Metallic"].default_value = 0.64 if i==1 else 0
        if i==2:
            mat.surface_render_method="BLENDED"
            bs.inputs["Alpha"].default_value=.24
            bs.inputs["Roughness"].default_value=.19
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Color"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = art if i==3 else (plank if wood_uv and i==0 else image)
        mix = nt.nodes.new("ShaderNodeMixRGB")
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1
        nt.links.new(tex.outputs[0], mix.inputs[1])
        nt.links.new(vc.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], bs.inputs[0])
        mesh.materials.append(mat)
    for p, i in zip(mesh.polygons, metal):
        p.material_index = i
    if name in ("mountain","van","sedan","suv","lorry"):
        mesh.set_sharp_from_angle(angle=radians(52))
        for polygon in mesh.polygons:
            polygon.use_smooth=True
        mod=ob.modifiers.new("Panel normals","WEIGHTED_NORMAL")
        mod.keep_sharp=True
        bpy.context.view_layer.objects.active=ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    elif name in ("gas_cylinder","sacks","tea_table","water_tank","commuter","dish","crates","handcart"):
        mesh.set_sharp_from_angle(angle=radians(48))
        for polygon in mesh.polygons:
            polygon.use_smooth=True
    print(
        "COUNT", name, sum(len(f) - 2 for f in faces), len(mesh.materials), flush=True
    )
    if radius:
        items[name] = dict(
            path="res://props/street/" + name + ("_still.tscn" if name in ("sedan","suv","van") else ".glb"),
            radius=radius,
            visibility_range=dist,
        )
    bpy.ops.export_scene.gltf(
        filepath=str(((traffic if moving or not radius else street) / (name + ".glb")).resolve()),
        export_format="GLB",
        export_image_format="JPEG",
        export_yup=True,
        export_vertex_color="ACTIVE",
    )
    bpy.data.objects.remove(ob, do_unlink=True)
    art_uv.clear()
    wood_uv.clear()
    for a in [verts, faces, colors, metal]:
        a.clear()


def wheel(x, y, z, bike=False, low=False):
    start=len(verts)
    R = 0.32 if bike else (0.31 if low else 0.39)
    t = 0.046 if bike else 0.092
    ring(
        D,
        x,
        y,
        z,
        R - t,
        t,
        24 if low else (36 if bike else 28),
        10 if bike else 8,
        1.14 if bike else 1.51,
    )
    if bike:
        ring(S, x, y, z, 0.235, 0.016, 36, 6, 1.85)
        for i in range(36):
            a = i * tau / 36
            b = a + (-0.54 if i % 2 else 0.54)
            tube(
                S,
                ((1 if i % 2 else -1) * 0.036, 0.056 * cos(b), 0.056 * sin(b)),
                (0, 0.232 * cos(a), 0.232 * sin(a)),
                0.0034,
                4,
            )
        tube(S, (-0.054, 0, 0), (0.054, 0, 0), 0.073, 24)
    else:
        tube(K, (x - 0.109, y, z), (x + 0.109, y, z), R - 0.16, 18)
        for s in [-1, 1]:
            X = x + s * 0.115
            tube(S, (X - s * 0.01, y, z), (X, y, z), R - 0.158, 22)
            tube("494a48",(X,y,z),(X+s*.004,y,z),R-.176,18)
            for j in range(6):
                a = (j+.5)*pi/3
                tube("aead9f",(X+s*.007,y,z),(X+s*.012,y+cos(a)*(R-.17),z+sin(a)*(R-.17)),.032,5,.019)
            tube(K, (X, y, z), (X + s * 0.036, y, z), 0.062, 10)
            for j in range(6):
                a = j * pi / 3
                Y = y + cos(a) * (R - 0.25)
                Z = z + sin(a) * (R - 0.25)
                tube(S,(X+s*.036,y+.042*cos(a),z+.042*sin(a)),(X+s*.041,y+.042*cos(a),z+.042*sin(a)),.009,5)
    if low:
        # A 185 mm section tyre, with the hub just inside the wing.
        for i in range(start,len(verts)):
            u,v,w=verts[i]
            verts[i]=(x+(u-x)*.635,v,w)
    if not low:
        blocks=32 if bike else 20
        for j in range(blocks):
            a = j * tau / blocks
            box(
                "302e2c",
                x,
                y + cos(a) * (R - 0.003),
                z + sin(a) * (R - 0.003),
                0.067 if bike else 0.198,
                0.013,
                0.034 if bike else 0.054,
                0,
                a,
            )


wheel(0, 0, 0, True)
save("bike_tire")
wheel(0, 0, 0)
save("jeep_tire")
# Backbone, tank, saddle and engine
tube(D, (0, 0.69, 0.62), (0, 0.81, -0.49), 0.046)
tube(D, (0, 0.81, -0.49), (0, 0.27, -0.18), 0.032)
box(D, 0, 0.795, 0.336, 0.302, 0.125, 0.804, 0.058)
box(K, 0, 0.748, 0.336, 0.318, 0.045, 0.809, 0.019)
for i in range(13):
    box("41403d", 0, 0.858, 0.04 + i * 0.05, 0.254, 0.005, 0.009)
ball(B, 0, 0.811, -0.265, 0.181, 0.153, 0.304, 24)
cyl(S, 0, 0.964, -0.29, 0.02, 0.044, 16)
box(B, 0, 0.612, 0.157, 0.259, 0.235, 0.32, 0.06)
box(S, 0, 0.412, 0, 0.274, 0.238, 0.36, 0.05)
for i in range(8):
    box("86827a", 0, 0.444 + i * 0.028, -0.156 - i * 0.009, 0.249, 0.016, 0.19, 0.007)
for s in [-1, 1]:
    ball("e3b15d", s * 0.172, 0.825, -0.267, 0.012, 0.018, 0.125, 12)
    tube(S, (s * 0.119, 0.4, 0.013), (s * 0.159, 0.4, 0.013), 0.103, 24)
    tube(D, (s * 0.086, 0.325, 0.68), (s * 0.086, 0.35, 0.008), 0.027)
    tube(S, (s * 0.091, 0.32, -0.68), (s * 0.091, 1.005, -0.462), 0.024, 12)
    tube(D, (s * 0.091, 0.69, -0.56), (s * 0.091, 0.99, -0.47), 0.033, 12)
    tube(S, (s * 0.101, 0.32, 0.68), (s * 0.101, 0.736, 0.417), 0.026)
    for j in range(13):
        cyl(K, s * 0.101, 0.433 + j * 0.019, 0.61 - j * 0.012, 0.01, 0.036)
    tube(S, (0, 1, -0.46), (s * 0.29, 1.098, -0.406), 0.015)
    tube(D, (s * 0.255, 1.098, -0.406), (s * 0.4, 1.098, -0.363), 0.023)
    tube(S, (s * 0.256, 1.1, -0.409), (s * 0.33, 1.305, -0.49), 0.007)
    ball(D, s * 0.33, 1.305, -0.49, 0.075, 0.05, 0.021)
    tube(K, (0, 0.316, 0.083), (s * 0.256, 0.316, 0.083), 0.023)
    for z in [-0.58, 0.716]:
        ball(O, s * 0.146, 0.771, z, 0.035, 0.033, 0.046)
for z in [-0.68, 0.68]:
    for i in range(-10, 11):
        a = i * 0.097
        box(S, 0, 0.32 + 0.359 * cos(a), z + 0.359 * sin(a), 0.139, 0.017, 0.041, 0, a)
tube(S, (0.179, 0.225, 0.072), (0.179, 0.31, 0.907), 0.055, 20, 0.069)
tube(D, (0.179, 0.31, 0.906), (0.179, 0.311, 0.915), 0.05, 16)
tube(S, (0, 0.393, -0.231), (0.179, 0.225, 0.073), 0.027, 12)
tube(S, (0, 0.919, -0.531), (0, 0.919, -0.699), 0.108, 24)
tube(L, (0, 0.919, -0.7), (0, 0.919, -0.714), 0.094, 24)
box(B, 0, 0.771, 0.756, 0.17, 0.079, 0.045, 0.018)
box(A, 0, 0.666, 0.773, 0.18, 0.098, 0.009)
# Kick lever, chain guard, pillion rail, drum cables and reflective mirror faces.
for s in [-1,1]:
    tube(S,(s*.157,.795,.39),(s*.184,.892,.694),.014)
    tube(S,(s*.184,.892,.694),(0,.892,.74),.014)
    tube(D,(s*.253,1.10,-.41),(s*.391,1.076,-.451),.008)
    ball("b6c1c4",s*.33,1.305,-.47,.067,.042,.005)
    tube(K,(s*.262,1.09,-.418),(s*.11,.96,-.562),.005)
    tube(K,(s*.11,.96,-.562),(s*.096,.32,-.68),.005)
    tube("524d46",(s*.105,.428,.271),(s*.201,.38,.328),.016)
    tube("1f1d1d",(s*.19,.38,.328),(s*.279,.38,.328),.021)
    tube(S,(s*.156,.33,.632),(s*.16,.35,.104),.024,6)
    for j in range(3):
        tube("c29b74",(s*(.166-j*.004),.84-j*.011,-.36),(s*(.157-j*.004),.789-j*.011,-.124),.006,5)
for x in [-.054,.054]:
    cyl(K,x,1.027,-.486,.095,.051,12)
    cyl("b2aa90",x,1.076,-.486,.005,.043,12)
tube(S,(.148,.4,.05),(.203,.561,.171),.011)
tube(K,(.203,.561,.171),(.264,.561,.171),.015)
save("commuter")

def cabin(cx,y,z):
    # The input point is the hip, in unscaled shell coordinates.
    for s in [-1,1]:
        x=s*cx
        box("403936",x,y-.117,z-.08,.49,.108,.495,.042)
        box("514a45",x,y+.137,z+.152,.482,.544,.115,.044,.145)
        box("655e56",x,y+.129,z+.088,.347,.47,.036,.015,.145)
        for d in [-1,1]:
            cyl(S,x+d*.072,y+.461,z+.195,.14,.009,6)
            box("3a3734",x+d*.197,y+.084,z+.071,.079,.395,.092,.025,.147)
        box("4c4642",x,y+.534,z+.201,.253,.152,.126,.042)
    box("393634",0,y+.021,z+.84,1.272,.334,.285,.06,.134)
    box("363433",0,y+.318,z-.648,1.364,.15,.253,.05)
    box("514c43",0,y+.298,z-.538,.305,.159,.081,.016)
    # Inclined wheel faces driver, clear of knees.
    hub=V((cx,y+.405,z-.414))
    tube(D,hub,(cx,y+.199,z-.658),.048)
    def rim(a):
        return hub+V((.171*cos(a),.15*sin(a),-.08*sin(a)))
    for j in range(18):
        tube("292727",rim(tau*j/18),rim(tau*(j+1)/18),.015,5)
    for a in (0,pi,-pi/2):
        tube(K,hub,rim(a),.023,5)
    box("393836",*hub,.144,.076,.064,.021)
    tube(K,(0,y-.09,z-.18),(0,y+.118,z-.23),.012)
    ball(D,0,y+.118,z-.23,.029,.034,.028,8)

def arch(x,y,z,radius):
    rings=[]
    for i in range(15):
        a=i*pi/14
        rings.append([(x+dx,y+sin(a)*rad,z+cos(a)*rad) for dx,rad in
                      [(-.024,radius),(.024,radius),(.024,radius+.038),(-.024,radius+.038)]])
    loft("494641",rings)

def seams(x,zs,bottom,top):
    for z in zs:
        box(D,x,(bottom+top)/2,z,.009,top-bottom,.012)
    box(D,x,bottom,(zs[0]+zs[-1])/2,.01,.012,zs[-1]-zs[0])
    for i in range(76):
        z=r(zs[0],zs[-1])
        y=bottom+r(0,.49)**2
        a=r(.002,.014)
        part(random.choice(["86745d","665748","a18f76"]),[(x,y-a,z),(x,y+a,z-a),(x,y,z+a)],[(0,1,2) if x>0 else (2,1,0)])

# Ladder frame and separate wings
box(D, 0, 0.487, 0, 1.26, 0.19, 3.56, 0.047)
box(P, 0, 0.664, 0.01, 1.56, 0.141, 3.74, 0.045)
box(P, 0, .958, 1.4, 1.56, .486, .961, .047)
box(P, 0, .851, -1.21, 1.56, .425, 1.31, .047)
cabin(.40,1.005,.18)
box(P, 0, 1.144, -1.199, 1.438, 0.247, 1.38, 0.08)
box(D, 0, 0.912, -1.873, 1.41, 0.48, 0.055, 0.023)
for i in range(10):
    box(P, (i - 4.5) * 0.086, 0.96, -1.909, 0.037, 0.36, 0.053, 0.014)
for z in [-1.975, 1.933]:
    box("555554", 0, 0.581, z, 1.941, 0.14, 0.167, 0.025)
for s in [-1, 1]:
    x = s * 0.795
    for z in [-1.212, 1.212]:
        box(P, x, 0.878, z, 0.377, 0.135, 1.034, 0.04)
        for j in [-1, 1]:
            box(P, x, 0.725, z + j * 0.549, 0.339, 0.071, 0.394, 0.02, j * 0.956)
    box(P, x, 0.797, 0, 0.121, 0.686, 1.243, 0.044)
    box(D, x, 0.424, 0, 0.324, 0.058, 1.327, 0.016)
    box(P, x, 1.108, 0.609, 0.111, 0.214, 2.47, 0.021)
    box("bb9b69", s * 0.861, 1.084, 0.61, 0.009, 0.04, 2.432)
    box(S, s * 0.883, 1.007, 0.338, 0.036, 0.037, 0.182, 0.009)
    for z in [-0.58, 0.553, 1.75]:
        box(P, x, 1.545, z, 0.048, 0.758, 0.055, 0.019)
    box(G, x, 1.56, 1.177, 0.028, 0.585, 1.079, 0.012)
    for z in [-1.212,1.212]:
        arch(s*.958,.389,z,.426)
    seams(s*.858,[-.535,.508],.551,1.116)
    for y in [.68,.967]:
        box(S,s*.869,y,-.54,.02,.04,.089)
        cyl(K,s*.888,y,-.54,.065,.011)
    box(G,x,1.54,-.012,.012,.665,1.072)
    for c,depth,rad in [(D,1.917,.141),(S,1.926,.124),(K,1.929,.103),("a7b9bf",1.931,.094),(G,1.933,.092)]:
        tube(c,(s*.559,.993,-1.898),(s*.559,.993,-depth),rad,20)
    for j in range(-3,4):
        box(S,s*.559+j*.021,.993,-1.934,.003,.159-abs(j)*.014,.003)
    box(D,s*.68,.59,-2.068,.151,.19,.07,.02)
    box(S,s*.778,.96,-.025,.008,.008,.892)
    box(O, s * 0.739, 0.803, -1.88, 0.128, 0.079, 0.05, 0.015)
    box(B, s * 0.688, 0.864, 1.88, 0.145, 0.196, 0.046, 0.014)
    box("aeafb0",s*1.022,1.449,-.47,.139,.172,.009)
    box("dca35e",s*.688,.919,1.908,.119,.056,.012)
    for i in range(6):
        box("893d32",s*.688,.79+i*.019,1.908,.129,.008,.013)
    tube(D,(s*.66,1.267,-.607),(s*.23,1.365,-.612),.011)
    tube(D, (x, 1.258, -0.52), (s * 1.022, 1.42, -0.504), 0.017)
    box(D, s * 1.022, 1.449, -0.504, 0.168, 0.206, 0.066, 0.029)
    for h in [2.067, 2.236]:
        tube(D, (x, h, -0.542), (x, h, 1.68), 0.022)
    for j in range(6):
        cyl(D, x, 2.12, -0.489 + j * 0.42, 0.241, 0.018)
box(G, 0, 1.573, -0.586, 1.526, 0.71, 0.033)
box(P, 0, 1.573, -0.607, 0.021, 0.71, 0.024)
box(K, 0, 1.174, -0.483, 1.46, 0.21, 0.29, 0.04)
box("84755f", 0, 1.934, 0.596, 1.802, 0.129, 2.621, 0.061)
for s in [-1,1]:
    box("84755f", s*.711, 1.523, 1.803, .185, .79, .072, .023)
for y in (1.273,1.87):
    box("84755f",0,y,1.803,1.59,.16,.072,.021)
box(G, 0, 1.58, 1.852, 1.253, 0.454, 0.03, 0.014)
for j in range(10):
    tube(D, (-0.8, 2.06, -0.51 + j * 0.24), (0.8, 2.06, -0.51 + j * 0.24), 0.018)
offset = len(verts)
wheel(0, 0, 0)
for i in range(offset, len(verts)):
    x, z, y = verts[i]
    verts[i] = (-z, -2.035 + x, y + 1.113)
def plate(z,y):
    d = copysign(1,z)
    box(D,0,y,z,.428,.148,.025,.009)
    box("c4bfa7",0,y,z+d*.016,.397,.115,.012)
    box("426458",-.163,y,z+d*.024,.061,.11,.009)
    for x in [-.108,.168]:
        box(K,x,y+.028,z+d*.025,.011,.011,.005)

plate(-2.069,.581)
plate(2.035,.585)
save("mountain")

def panel(c,rows,reverse=False):
    # An open grid. Adjacent panels share a border, without closing
    # the bonnet across the passenger compartment or filling a wheel well.
    n=len(rows[0])
    quads=[]
    for j in range(len(rows)-1):
        for i in range(n-1):
            a=j*n+i
            q=(a,a+1,a+n+1,a+n)
            quads.append(q[::-1] if reverse else q)
    part(c,sum(rows,[]),quads)

def shoulder(paint,front,back):
    # Straight beltline. The returns under each wing follow the same
    # elliptical cut as the sheet metal. The tyres centre on x = +/-.732.
    def height(z):
        return .947-.124*max(0,-z+front)-.038*max(0,z-back)
    knots=[(-1.99,.742,.337),(-1.958,.798,.337),(-1.914,.819,.337)]
    wells=[]
    for centre in [-1.23,1.23]:
        arc=[(centre-.352*cos(a*pi/18),.836,.33+.338*sin(a*pi/18)) for a in range(19)]
        wells.append(arc)
        knots.extend([(centre-.411,.821,.337),*arc,(centre+.411,.821,.337)])
    knots.extend([(1.914,.819,.337),(1.958,.798,.337),(1.99,.742,.337)])
    knots.extend([(z,.821,.337) for z in [-.54,.09,.52]])
    knots.sort()
    for s in [-1,1]:
        profile=[]
        for z,w,base in knots:
            top=height(z)
            x=min(.822,w)
            profile.append([(s*w,base,z),(s*w,base+.021,z),(s*x,.719,z),
                            (s*(x-.003),top-.057,z),(s*(x-.014),top-.022,z),
                            (s*min(.754,x),top,z),(s*min(.716,x-.025),top,z)])
        panel(paint,profile,s<0)
        for arc in wells:
            panel("343337",[[(s*w,y,z),(s*.588,y,z)] for z,w,y in arc],s<0)
            panel("242426",[[(s*.588,.308,z),(s*.588,y,z)] for z,w,y in arc],s<0)
            panel(paint,[[(s*(w+.002),y,z),(s*(w+.003),y+.017,z),
                          (s*(w-.004),y+.037,z)] for z,w,y in arc],s<0)
        box("383733",s*.711,.702,.03,.073,.412,1.74,.026)
        box("383733",s*.711,.738,-1.31,.073,.225,.94,.026)
        box("383733",s*.711,.814,1.31,.073,.225,.94,.026)
    box("312f2f",0,.326,0,1.19,.055,3.53)
    for end,start in [(-1,front),(1,back)]:
        z=end*1.99
        panel(paint,[[(x,y,z) for x in [-.742,.742]] for y in [.337,height(z)]],end<0)
        # One shallow pressing from the windscreen to the grille, including
        # two longitudinal swages and narrow shut lines along each wing.
        rows=[]
        for t in [0,.11,.86,.96,1.]:
            q=start+(z-start)*t
            rows.append([(x,height(q)+rise*(1-t*t),q) for x,rise in
                         [(-.726,0),(-.59,.003),(-.51,.009),(-.457,.014),(0,.019),
                          (.457,.014),(.51,.009),(.59,.003),(.726,0)]])
        panel(paint,rows,end>0)
        for s in (-1,1):
            panel("373937",[[(s*(.621-.041*t+dx),height(q)+.0045,q) for dx in (-.003,.003)]
                              for t,q in [(0,start),(1,z)]],s*end>0)
        panel("333435",[[(x,height(z)-dy,z+end*.002) for x in (-.72,.72)] for dy in (.023,.03)],end<0)

wheel(0,0,0,low=True)
save("radial",moving=True)

for kind in ["van","sedan","suv"]:
    van=kind=="van"
    suv=kind=="suv"
    paint={"van":"c6c3b9","sedan":"4d7285","suv":"a4aaae"}[kind]
    h=.84 if van else (.699 if suv else .505)
    front=-1.68 if van else -1.123
    back=1.833 if van or suv else 1.469
    slope=.229 if van else .569
    tail=.122 if van or suv else .453
    shoulder(paint,front,back)
    for end in (-1,1):
        box("514f4c",0,.433,end*1.805,1.598,.16,.43,.062)
    cabin(*{"sedan":(.36,.54,.12),"suv":(.355,.633,.106),"van":(.40,.78,-.55)}[kind])
    # Bow the glass in plan, with a black ceramic border and a convex roof.
    def section(t):
        w=.744-.094*t+.012*sin(pi*t)
        y=.937+h*t
        a=front+slope*t
        b=back-tail*t
        return [(x*w,y,z) for x,z in [(-1,a),(-1,b),(-.89,b+.038),(0,b+.081),(.89,b+.038),(1,b),(1,a),(.89,a-.049),(0,a-.103),(-.89,a-.049)]]
    loft(G,[section(t) for t in (0,.56,1)],False)
    for t in [.013,.979]:
        loft("26292a",[[(x*1.009,y+dy,z*1.009) for x,y,z in section(t)] for dy in (-.015,.018)],False)
    loft(paint,[[(x*k,y+dy,(z-.14)*k+.14) for x,y,z in section(1)] for k,dy in [(1.012,-.016),(1.018,.009),(1.004,.029),(.949,.049),(.77,.062),(.48,.067)]])
    box(K,0,h+.841,front+slope+.013,.254,.073,.047,.021)
    cyl(D,0,h+.881,front+slope+.013,.11,.014)
    for side in [-1,1]:
        seams(side*.822,[-.852,.092,.874],.485,.891)
        box(D,side*.822,.585,0,.012,.023,1.728,.004)
        box("6c6963",side*.818,.384,0,.03,.077,1.69,.014)
        # Folded A and C posts wrap the edges of the glazing. The B post
        # follows its slight outward bow and runs into the roof flange.
        spans=[(front,slope,.062,.046),(back,-tail,-.243,-.147)]
        steps=[0,.56,1.]
        for z,dz,bottom,top in spans:
            rows=[]
            for t in steps:
                w,y,_=section(t)[5]
                q=z+dz*t
                direction=copysign(1,z)
                rows.append([(side*w*.91,y,q+direction*.049),
                             (side*(w+.008),y,q+direction*.008),
                             (side*(w+.008),y,q+bottom*(1-t)+top*t)])
            panel(paint,rows,side*z<0)
        for z in [.095]+([1.01] if van or suv else []):
            panel("343738",[[(side*(section(t)[5][0]+.006),.937+h*t,z+d) for d in [-.047,.047]]
                              for t in steps],side>0)
        for z in [-.016,.83]:
            box(K,side*.825,.813,z-.05,.02,.044,.165,.006)
        for z in [-.055,.742]:
            box(S,side*.837,.821,z,.026,.029,.147)
        tube(D,(side*.736,.964,front+.206),(side*.864,1.034,front+.295),.036)
        box(paint,side*.895,1.062,front+.309,.214,.116,.147,.049)
        box(D,side*.895,1.062,front+.382,.198,.103,.016,.006)
        box("b3c2c4",side*.895,1.062,front+.392,.175,.084,.009)
        box(D,side*.535,.706,-1.97,.393,.162,.066,.024)
        box("c2c9c7",side*.524,.706,-2.01,.319,.125,.025,.01)
        box("ae7741",side*.699,.707,-2.019,.054,.117,.023)
        for j in range(2):
            tube(S,(side*(.444+j*.15),.705,-2.032),(side*(.444+j*.15),.705,-2.038),.052,12)
        for j in range(2):
            tube("a9b7bc",(side*(.444+j*.15),.705,-2.039),(side*(.444+j*.15),.705,-2.044),.041,12)
            tube("ece2c3",(side*(.444+j*.15),.705,-2.044),(side*(.444+j*.15),.705,-2.048),.017,8)
        for j in range(8): box(S,side*(.39+j*.04),.706,-2.049,.003,.11,.003)
        box("978775",side*.685,.437,-2.013,.141,.056,.018)
        tube(D,(side*.64,.953,front-.022),(side*.12,.998,front+.034),.01,5)
        box(D,side*.566,.749,1.977,.385,.182,.056,.016)
        box("992c22",side*.57,.76,2.008,.352,.13,.02,.009)
        box("d18d41",side*.682,.788,2.022,.104,.048,.011)
        box("c8b9a0",side*.459,.787,2.022,.087,.045,.011)
        for j in range(3):
            box("6d231c",side*.568,.701+j*.018,2.021,.335,.004,.007)
        tube("272826",(side*.368,.867,1.954),(side*.365,.574,2.008),.006,5)
        tube(K,(side*.357,.546,2.008),(0,.546,2.008),.007,5)
        if not (van or suv):
            tube("414547",(side*.57,.897,1.904),(side*.507,.965,1.498),.005,5)
        if suv:
            tube(D,(side*.564,1.751,-.47),(side*.564,1.751,1.618),.027)
    box(D,0,.705,-1.991,.701,.225,.036,.016)
    for j in range(3 if van else 4):
        box("97968e",0,.637+j*(.062 if van else .046),-2.012,.658,.009,.017)
    for j in range(-6,7):
        box("464a48",j*.048,.71,-2.009,.007,.179,.009)
    if suv:
        for x in range(-3,4): box(K,x*.088,.705,-2.027,.017,.221,.019)
    plate(-2.047,.442)
    plate(2.018,.708)
    for x in [-.31,.31]:
        box(D,x,.451,-2.022,.158,.083,.016)
    box("2f2f2d",0,.863,1.965,.26,.039,.039,.011)
    box(S,0,.833,1.982,.729,.018,.019)
    tube(K,(-.566,.32,1.714),(-.566,.32,2.01),.044,10)
    tube(D,(-.566,.32,2.01),(-.566,.32,2.016),.037,10)
    # Save a bare shell for moving traffic, then bake tyres into the parked copy.
    shell=(verts[:],faces[:],colors[:],metal[:])
    if suv:
        verts[:]=[(x*1.127,z*1.133,y*1.106) for x,z,y in verts]
    save(kind,moving=True)
    verts[:],faces[:],colors[:],metal[:]=shell
    for side in [-1,1]:
        for z in [-1.23,1.23]:
            wheel(side*.732,.31,z,low=True)
    if suv:
        verts[:]=[(x*1.127,z*1.133,y*1.106) for x,z,y in verts]
    save(kind,2.55 if suv else 2.2,95)
for transformer in [False, True]:
    cyl("989181", 0, 4.6, 0, 9.2, 0.171, 10, 0.101)
    for h in [7.8, 8.87]:
        box(K, 0, h, 0, 2.67, 0.093, 0.12)
        for s in [-1, 1]:
            tube(K, (0, h - 0.72, 0), (s * 0.891, h, 0), 0.029)
            for x in [0.67, 1.208]:
                cyl(K, x * s, h + 0.151, 0, 0.32, 0.029)
                for j in range(3):
                    cyl("485448", x * s, h + 0.128 + j * 0.064, 0, 0.05, 0.084)
    if transformer:
        box(K, 0, 5, 0.44, 1.471, 0.101, 1)
        box(P, 0, 5.62, 0.65, 1.169, 1.125, 0.77, 0.05)
        for i in range(17):
            box(P, (i - 8) * 0.064, 5.6, 1.082, 0.029, 0.842, 0.181)
        for x in [-0.4, 0, 0.4]:
            cyl(K, x, 6.34, 0.65, 0.33, 0.062)
            tube(D, (x, 6.48, 0.65), (x * 2, 7.95, 0), 0.017)
    save("transformer" if transformer else "power_pole", 0.45, 175)
cyl(S, 0, 3.15, 0, 6.3, 0.096, 10, 0.048)
tube(S, (0, 5.49, 0), (0, 5.91, -1.22), 0.045)
box(K, 0, 5.931, -1.25, 0.421, 0.111, 0.731, 0.042)
box(L, 0, 5.876, -1.25, 0.38, 0.029, 0.65)
box(G, 0, 6.449, 0, 1.292, 0.062, 0.912, 0, 0.31)
for i in range(9):
    box(S, (i - 4) * 0.158, 6.484, 0, 0.011, 0.008, 0.913, 0, 0.31)
save("solar_lamp", 0.22, 115)
for x in [-0.682, 0.682]:
    for z in [-0.2, 0.2]:
        cyl(K, x, 0.216, z, 0.432, 0.042)
    tube(K, (x, 0.36, 0.208), (x, 0.978, 0.32), 0.037)
for i in range(5):
    board(0, 0.46, i * 0.111 - 0.228, 1.72, 0.061, 0.103, 0.012)
for i in range(3):
    board(0, 0.622 + i * 0.132, 0.277 + i * 0.025, 1.72, 0.119, 0.052, 0.012, 0.18)
save("bench", 0.95)
for x, y, z in [(-0.319, 0, 0), (0.319, 0, 0), (-0.271, 0.353, 0)]:
    for s in [-1, 1]:
        for h in [0.064, 0.18, 0.291]:
            board(x, h + y, z + s * 0.198, 0.602, 0.092, 0.022)
            board(x + s * 0.288, h + y, z, 0.03, 0.092, 0.401)
        for t in [-1, 1]:
            board(x + s * 0.264, y + 0.176, z + t * 0.169, 0.038, 0.352, 0.036)
    for i in range(36):
        ball(
            random.choice(["bb864e", "c4a261"] if x < 0 else ["698244", "8f9b57"]),
            x + (i % 7 - 3) * 0.076,
            y + r(0.276, 0.318),
            z + (i // 7 - 2) * 0.067,
            0.042,
            0.045,
            0.044,
            6,
        )
save("crates", 0.72, 42)
for i in range(4):
    x = i % 2 * 0.475 - 0.23
    z = i // 2 * 0.42 - 0.21
    ball("9d907e", x, 0.339, z, 0.259, 0.392, 0.226, 12)
    cyl(W, x, 0.698, z, 0.126, 0.042, 9, 0.103)
save("sacks", 0.65, 46)
cyl(B, 0, 0.36, 0, 0.592, 0.178, 16)
for h in [0.081, 0.651]:
    ball(B, 0, h, 0, 0.178, 0.092, 0.178, 16)
cyl(K, 0, 0.758, 0, 0.103, 0.041)
cyl(B, 0, 0.807, 0, 0.067, 0.111)
for h in [.062,.343,.645]: cyl("664c43",0,h,0,.021,.182,20)
save("gas_cylinder", 0.21, 39)
for i in range(5):
    board(0, .783+r(-.003,.003), (i-2)*.159, 1.401, .07, .155, .008)
for s in [-1,1]:
    board(0,.705,s*.318,1.26,.095,.039)
    board(s*.603,.34,0,.055,.052,.68)
for s in [-1, 1]:
    for t in [-1, 1]:
        board(s * 0.608, 0.389, t * 0.309, 0.071, 0.778, 0.069)
ball(S, -0.264, 0.964, 0, 0.154, 0.156, 0.154, 16)
tube(S, (-0.169, 0.95, 0), (0.017, 1.132, 0), 0.049, 10, 0.021)
cyl(K, -0.264, 1.121, 0, 0.067, 0.049)
for i in range(10):
    a = i * 0.32
    tube(
        K,
        (-0.264 + 0.179 * cos(a), 1.025 + 0.23 * sin(a), 0),
        (-0.264 + 0.179 * cos(a + 0.32), 1.025 + 0.23 * sin(a + 0.32), 0),
        0.013,
    )
for i in range(6):
    cyl("9eb5b4", 0.152 + i % 3 * 0.117, 0.875, i // 3 * 0.15, 0.118, 0.034, 10, 0.046)
    cyl("62371f",.152+i%3*.117,.932,i//3*.15,.007,.039,10)
# Biscuit tin with two bands and a raised lid, enamel flask and saucers.
for x,z,h,c in [(-.54,.218,.32,"526761"),(-.54,-.163,.231,"986044"),(.547,.152,.23,"76534b")]:
    cyl(c,x,.819+h/2,z,h,.085,12)
    for y in [.835,.848,.812+h]:
        cyl("bfa679",x,y,z,.009,.088,12)
    cyl("44403b",x,.828+h,z,.024,.035,10)
for i in range(4):
    cyl("cdc3a2",.178,.827+i*.013,-.218,.017,.064,12,.082)
# Shop board with a hand-painted teacup, readable from either side.
board(.524,1.108,-.279,.033,.584,.038)
box("365553",.524,1.31,-.279,.365,.231,.031,.012)
for side in (-1,1):
    z=-.279+side*.018
    box("e5cfa1",.515,1.242,z,.201,.012,.005)
    for j in range(4):
        box("e5cfa1",.515,1.262+j*.018,z,.094+j*.019,.02,.006)
    for j in range(3):
        tube("e5cfa1",(.459+j*.047,1.341,z),(.477+j*.047,1.387,z),.005,4)
    for j in range(6):
        a=pi*j/6
        tube("e5cfa1",(.585+.035*sin(a),1.291+.026*cos(a),z),(.585+.035*sin(a+pi/6),1.291+.026*cos(a+pi/6),z),.006,4)
save("tea_table", 0.87, 43)
for s in [-1, 1]:
    ring(D, s * 0.59, 0.342, 0, 0.316, 0.03)
    for i in range(10):
        tube(
            S,
            (s * 0.59, 0.342, 0),
            (s * 0.59, 0.342 + 0.3 * cos(i * 0.628), 0.3 * sin(i * 0.628)),
            0.009,
            5,
        )
    board(s * 0.39, 0.621, 0.384, 0.069, 0.082, 2.21)
    board(s * 0.483, 0.813, 0, 0.048, 0.201, 1.391)
tube(K, (-0.62, 0.342, 0), (0.62, 0.342, 0), 0.039)
for i in range(8):
    board(0, 0.684, (i - 3.5) * 0.17, 1, 0.053, 0.166)
for x in [-0.423, 0.423]:
    box(K, x, 0.502, 0, 0.053, 0.321, 0.085)
# Removable slatted trays. Keep the load clear of the handles.
for z in (-.65,-.214,.214,.65):
    board(0,.809,z,.924,.184,.021)
for k,colorset in enumerate([["a9442f","8e3925","b55d39"],["9b9d49","879144","bac06b"],["e29e45","c77933","d68a3c"]]):
    z0=(k-1)*.428
    box("705443",0,.787,z0,.91,.145,.404)
    for row in range(3):
        for col in range(7):
            x=(col-3)*.124+r(-.012,.012)
            z=z0+(row-1)*.128+r(-.01,.01)
            size=r(.054,.068)
            y=.881+r(-.009,.018)+.031*(1-abs(x)*2)
            ball(random.choice(colorset),x,y,z,size,size*.91,size,6)
            if (row+col)%3==0:
                tube("5d5135",(x,y+.043,z),(x+.009,y+.067,z+.005),.004,4)
                part("596535",[(x,y+.06,z),(x+.023,y+.077,z-.013),(x+.051,y+.066,z-.017),(x+.023,y+.066,z+.016)],[(0,1,2,3),(3,2,1,0)])
for s in (-1,1):
    board(s*.411,.349,-.519,.047,.694,.043)
    board(s*.411,.043,-.519,.099,.057,.089)
    tube("443b30",(s*.39,.621,1.28),(s*.39,.621,1.5),.05)
save("handcart", 1.2)
cyl("465765", 0, 0.631, 0, 1.262, 0.558, 24)
for i in range(6):
    cyl("374754", 0, 0.112 + 0.209 * i, 0, 0.062, 0.579, 24)
cyl("465765", 0, 1.34, 0, 0.16, 0.558, 24, 0.32)
cyl(K, 0, 1.437, 0, 0.053, 0.31, 20)
save("water_tank", 0.62, 112)
cyl(K, 0, 0.369, 0, 0.74, 0.037)
tube(A, (0, 0.742, 0), (0, 0.891, -0.184), 0.071, 24, 0.511)
tube(K, (0, 0.652, -0.398), (0, 1.128, -0.573), 0.018)
ball(S, 0, 1.128, -0.573, 0.061, 0.061, 0.061)
save("dish", 0.56, 92)
for j in range(5):
    for i in range(8):
        box(
            random.choice(["837868", "a08c74", "6c635c", "8e847b"]),
            -1.75 + i * 0.5,
            j * 0.214 + 0.106,
            r(-0.024, 0.024),
            0.498,
            r(0.212, 0.247),
            r(0.38, 0.445),
            r(0.032, 0.071),
        )
save("stone_wall", 2.04, 90)
for i in range(4):
    box(
        "ba9953" if i % 2 else D,
        (i - 1.5) * 0.303,
        0.298,
        0,
        0.308,
        0.596,
        0.518,
        0.031,
    )
save("barrier", 0.69, 76)
for x in [-1.24, 1.24]:
    cyl(K, x, 1.082, 0, 2.164, 0.028)
    box(K, x, 0.024, 0, 0.081, 0.049, 0.911)
tube(K, (-1.28, 2.15, 0), (1.28, 2.15, 0), 0.038)
for j, c in enumerate(["744743", "465d62", "83554c", "665364"]):
    x = (j - 1.5) * 0.601
    box(c, x, 1.316, 0, 0.581, 1.68, 0.043)
    for s in [-1, 1]:
        box("c4ab89", x + s * 0.24, 1.316, 0.026, 0.025, 1.67, 0.008)
    for i in range(7):
        y = 0.583 + i * 0.239
        for k in range(-4, 5):
            box("dcad79", x, y + k * 0.023, 0.029, 0.045 * (5 - abs(k)), 0.024, 0.01)
save("shawls", 1.36, 51)
if "--street-life" in sys.argv:
    print("Street life baked")
    sys.stdout.flush()
    sys.exit(0)
(street / "street.gd").write_text(
    "extends RefCounted\n\nstatic func items() -> Dictionary:\n\treturn "
    + json.dumps(items, indent="\t").replace("\n", "\n\t")
    + "\n"
)
exec(Path("tools/assets/objects/lorry.py").read_text(encoding="utf8"))
