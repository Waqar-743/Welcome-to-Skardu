"""Kharpocho Fort from its mapped outline and photographs. Blender 4.5. Coordinates are game metres relative to (-2575, 171, -990).
UV = metres. Vertex colour: r = baked occlusion, g = material layer / 16, b = tint variation."""
import bpy,bmesh,math,random
from mathutils import Vector,noise
random.seed(4); OX,OY,OZ=-2575.,171.,-990.
ST,PL,WO,WH,MUD,SL=13,8,14,6,5,9
fy=lambda x:-.05*(x)          # terrace level at local x
bm=bmesh.new(); uv=bm.loops.layers.uv.new("UVMap"); lay=bm.faces.layers.int.new("layer"); tin=bm.faces.layers.float.new("tint")
G=lambda x,y,z:Vector((x,-z,y))   # game (x up-y z) -> blender z-up
def quad(ps,l,t,uvs):
    try: f=bm.faces.new([bm.verts.new(p) for p in ps])
    except ValueError: return
    f[lay]=l; f[tin]=t
    for q,u in zip(f.loops,uvs): q[uv].uv=u
def j(p,a=.10): # irregular masonry: neighbours share the same offset, so no cracks open
    n=noise.noise_vector(p*.55)*a+noise.noise_vector(p*2.1)*a*.45; return p+Vector((n.x,n.y,n.z*.5))
def slab(a,b,y0,y1,th,l,rough=.10,step=1.1,batter=0.,u0=0,top=None,cap=None,ends=True):
    """upright box from a to b (x,z), outer side on the right of a->b"""
    a=Vector(a); b=Vector(b); L=(b-a).length; d=(b-a)/L; n=Vector((-d.y,d.x))*-1; nx=max(1,round(L/step)); t0=random.random()
    f0=y0 if callable(y0) else lambda s:y0; f1=y1 if callable(y1) else lambda s:y1
    def P(i,k,ny,side):
        s=i/nx; lo,hi=f0(s*L),f1(s*L); y=lo+(hi-lo)*k/ny; o=(th/2+batter*(1-k/ny)) if side else -th/2; q=a+d*s*L+n*o; return j(G(q.x,y,q.y),rough),(u0+s*L,y)
    H=max(f1(s)-f0(s) for s in(0,L/2,L)); ny=max(1,round(H/step))
    for i in range(nx):
        for k in range(ny):
            for side in(1,0):
                c=[P(i,k,ny,side),P(i+1,k,ny,side),P(i+1,k+1,ny,side),P(i,k+1,ny,side)]
                if side: c.reverse()
                quad([x[0] for x in c],l,t0,[x[1] for x in c])
        c=[P(i,ny,ny,1),P(i+1,ny,ny,1),P(i+1,ny,ny,0),P(i,ny,ny,0)]; c.reverse(); quad([x[0] for x in c],cap if cap is not None else l,t0,[(c[0][1][0],0),(c[1][1][0],0),(c[2][1][0],th),(c[3][1][0],th)])
    if ends:
        for i in(0,nx):
            for k in range(ny):
                c=[P(i,k,ny,0),P(i,k,ny,1),P(i,k+1,ny,1),P(i,k+1,ny,0)]
                if i==0: pass
                else: c.reverse()
                quad([x[0] for x in c],l,t0,[(0,c[0][1][1]),(th,c[1][1][1]),(th,c[2][1][1]),(0,c[3][1][1])])
def merlons(a,b,y,out,h=1.15,w=1.75,gap=.28,th=.55,miss=.06):
    a=Vector(a); b=Vector(b); L=(b-a).length; d=(b-a)/L; n=Vector((-d.y,d.x))*-1; s=.1
    while s+w<L:
        if random.random()>miss:
            c=a+d*s+n*out; e=c+d*w*random.uniform(.93,1.0); yy=y(s) if callable(y) else y; hh=h*random.uniform(.8,1.08); slab(c,e,yy-.15,(lambda q,hh=hh,yy=yy:yy+hh-.22*(abs(q/w*2-1)**3)),th,PL,.045,.6)
        s+=w+gap
def wall(a,b,h,th=2.3,down=10,batter=.9,bands=(1.7,3.7,5.6),crest=True,ruin=0.):
    y=lambda A,B:(lambda s:fy(A[0]+(B[0]-A[0])*s/(Vector(B)-Vector(A)).length))
    f=y(a,b); top=lambda s:f(s)+h-(ruin*(.5+.5*math.sin(s*1.3+a[0]))*(.6+.4*math.sin(s*.37)) if ruin else 0)
    slab(a,b,lambda s:f(s)-down,top,th,ST,.13,1.15,batter,u0=a[0]+a[1],cap=MUD)
    A,B=Vector(a),Vector(b); d=(B-A).normalized(); n=Vector((-d.y,d.x))*-1
    for k in bands:                       # timber lacing
        if k<h-.4 and not ruin: o=th/2+batter*(h-k)/(h+down)+.02; slab(A+n*o,B+n*o,lambda s,k=k:f(s)+k,lambda s,k=k:f(s)+k+.15,.12,WO,.02,3.2)
    if crest and not ruin: merlons(a,b,lambda s:f(s)+h,th/2-.35)
def bastion(cx,cz,r,h,down=11,crest=True,N=18):
    y=fy(cx)
    ring=lambda R:[(cx+R*math.cos(t*2*math.pi/N),cz+R*math.sin(t*2*math.pi/N)) for t in range(N)]
    R=ring(r)
    ks=[-down+i*1.2 for i in range(int((h+down)/1.2)+1)]+[h]
    rad=lambda k:r+1.0*(h-k)/(h+down)
    for t in range(N):
        for k0,k1 in zip(ks,ks[1:]):
            q=lambda t,k:j(G(cx+rad(k)*math.cos(t*2*math.pi/N),y+k,cz+rad(k)*math.sin(t*2*math.pi/N)),.13); arc=2*math.pi*r/N
            quad([q(t+1,k0),q(t,k0),q(t,k1),q(t+1,k1)],ST,.4,[((t+1)*arc,k0),(t*arc,k0),(t*arc,k1),((t+1)*arc,k1)])
        a=t*2*math.pi/N; b=(t+1)*2*math.pi/N
        quad([G(cx,y+h-.9,cz),j(G(cx+r*math.cos(b),y+h-.9,cz+r*math.sin(b)),0),j(G(cx+r*math.cos(a),y+h-.9,cz+r*math.sin(a)),0)],MUD,.5,[(cx,cz),(cx+r*math.cos(b),cz+r*math.sin(b)),(cx+r*math.cos(a),cz+r*math.sin(a))])
        i0,i1=[(cx+(r-.7)*math.cos(q_),cz+(r-.7)*math.sin(q_)) for q_ in(a,b)]; o0,o1=[(cx+r*math.cos(q_),cz+r*math.sin(q_)) for q_ in(a,b)]
        hh=h+(.9 if crest and t%2==0 else .05)
        slab(o1,o0,y+h-1.0,y+hh,.5,PL if crest else ST,.05,1.4)
def room(cx,cz,w,d,h,roof=True,door=(0,1),ruin=0):
    y=fy(cx); x0,x1,z0,z1=cx-w/2,cx+w/2,cz-d/2,cz+d/2; t=.55
    cs=[((x1,z1),(x0,z1)),((x0,z1),(x0,z0)),((x0,z0),(x1,z0)),((x1,z0),(x1,z1))]
    for i,(a,b) in enumerate(cs):
        A,B=Vector(a),Vector(b); L=(B-A).length; D=(B-A)/L
        top=lambda s,i=i:y+h-(ruin*abs(math.sin(s*1.1+i*2)) if ruin else 0)
        if i==door[0]:
            m=L/2; slab(A,A+D*(m-.55),y-1,top,t,ST,.08,1.0); slab(A+D*(m+.55),B,y-1,top,t,ST,.08,1.0)
            if not ruin or h>2.6: slab(A+D*(m-.9),A+D*(m+.9),y+2.05,y+2.25,t+.12,WO,.02,2)
            if h>2.4 and not ruin: slab(A+D*(m-.55),A+D*(m+.55),y+2.25,y+h,t,ST,.05,1)
            for q in(-.55,.47): slab(A+D*(m+q),A+D*(m+q+.09),y-.2,y+2.05,t+.08,WO,.01,2)
        else: slab(a,b,y-1.2,top,t,ST if i%2 else MUD,.08,1.0)
    if roof:
        slab((x1+.35,cz),(x0-.35,cz),y+h,y+h+.32,d+.7,MUD,.06,1.3)
        for k in range(int(w/.6)): slab((x0+.3+k*.6,z1+.6),(x0+.3+k*.6,z0-.6),y+h-.16,y+h-.02,.13,WO,.01,9)
L=lambda x,z:(x-OX,z-OZ)
# curtain walls, clockwise seen from above so that "right of travel" is outside
Wt,Gt=L(-2616,-963),L(-2604,-967)
S0,S1,S2,E1,E2,N1,N2,N3,W1=L(-2598.5,-965),L(-2572.5,-962.5),L(-2546,-964.5),L(-2523,-988),L(-2519.5,-1020),L(-2548,-1023),L(-2590,-1020),L(-2634,-1014),L(-2634,-1000)
wall(S1,S0,6.4,down=13); wall(S2,S1,5.8,down=13); wall(E1,S2,5.6,down=12); wall(E2,E1,5.4,down=12); wall(N1,E2,5.0,down=9); wall(N2,N1,5.0,down=9); wall(N3,N2,4.6,down=6,ruin=1.6); wall(W1,N3,3.8,down=4,ruin=1.8)
wall(L(-2617.5,-967),W1,3.0,down=4,ruin=1.5,th=1.4,batter=.3)
for x,z,r,h in((-2572.5,-961.5,4.0,6.2),(-2546,-965,4.6,6.6),(-2522.5,-988,3.6,6.4),(-2519.5,-1020.5,4.6,6.6),(-2548,-1023,4.2,5.9),(-2590,-1020,4.2,5.9)): bastion(*L(x,z),r,h)
# square corner tower west of the gate, with its open window
tx,tz=Wt; ty=fy(tx); tw=4.4
for a,b in(((tx+tw,tz+tw),(tx-tw,tz+tw)),((tx-tw,tz+tw),(tx-tw,tz-tw)),((tx-tw,tz-tw),(tx+tw,tz-tw)),((tx+tw,tz-tw),(tx+tw,tz+tw))):
    slab(a,b,ty-13,ty+6.2,1.1,ST,.14,1.15,1.1,cap=MUD); A,B=Vector(a),Vector(b); 
    for k in(-1.5,1,3.4): d=(B-A).normalized(); n=Vector((-d.y,d.x))*-1; o=.6+1.1*(6.2-k)/19.2; slab(A+n*o-d*.3,B+n*o+d*.3,ty+k,ty+k+.16,.12,WO,.02,3)
    slab(A,A+(B-A)*.38,ty+6.0,lambda s:ty+7.3-.25*abs(math.sin(s*3)),.7,ST,.1,.8); slab(A+(B-A)*.6,B,ty+6.0,lambda s:ty+7.2-.4*abs(math.sin(s*2.3)),.7,ST,.1,.8)
# gatehouse: recessed arch between tower and curtain
gx,gz=Gt; gy=fy(gx); hw=1.45
for sgn in(-1,1):
    x0=gx+sgn*hw; x1=gx+sgn*4.4; a,b=((x1,gz),(x0,gz)) if sgn>0 else ((x0,gz),(x1,gz)); slab(a,b,gy-7,gy+5.6,4.2,ST,.11,1.0,.35,cap=MUD)
    slab((x0-sgn*.02,gz+2.25),(x0-sgn*.22,gz+2.25) ,gy-.3,gy+2.5,.35,WO,.01,3)
seg=9
for i in range(seg):
    a0,a1=math.pi*i/seg,math.pi*(i+1)/seg; f=lambda a,z:G(gx+hw*math.cos(a),gy+2.45+1.0*math.sin(a),z); top=gy+4.4
    for z,fl in((gz+2.1,0),(gz-2.1,1)):
        p=[f(a0,z),G(gx+hw*math.cos(a0),top,z),G(gx+hw*math.cos(a1),top,z),f(a1,z)]
        if fl: p.reverse()
        quad(p,ST,.3,[(q.x,q.z) for q in p])
    quad([f(a0,gz-2.1),f(a0,gz+2.1),f(a1,gz+2.1),f(a1,gz-2.1)],PL,.4,[(0,i*.5),(4.2,i*.5),(4.2,i*.5+.5),(0,i*.5+.5)])
slab((gx+hw,gz),(gx-hw,gz),top,gy+5.6,4.2,ST,.05,1.4,cap=MUD); merlons((gx+4.4,gz),(gx-4.4,gz),gy+5.6,1.75)
for k in range(8): slab((gx-3.6+k,gz+2.7),(gx-3.6+k,gz+1.8),gy+5.15,gy+5.32,.16,WO,.01,9)
# rooms along the inside, store rooms, the little mosque, ruined quarters
for x,z,w,d,h,rf,dr,ru in((-2580,-970.8,9,5,3.0,1,(2,1),0),(-2558,-971.5,10,5,3.0,1,(2,1),0),(-2531,-990.5,5,7,2.9,1,(1,1),0),(-2527,-1004,5,9,2.9,1,(1,1),0),(-2564,-1015.5,11,5,2.8,1,(0,1),0),(-2606,-1011,8,6,2.9,0,(0,1),1.7),(-2624,-1005,9,7,3.1,0,(3,1),1.9),(-2620,-985,7,6,2.7,0,(3,1),1.5),(-2578,-1013.5,6,5,2.6,0,(0,1),1.3)): room(*L(x,z),w,d,h,bool(rf),dr,ru)
room(*L(-2596,-1001),6,6,4.2,True,(3,1)); mx,mz=L(-2596,-1001); my=fy(mx)+4.5
for r0,r1,y0,y1 in((4.2,1.6,0,1.5),(1.9,.05,2.0,3.6)):
    c0=[(mx+sx*r0,mz+sz*r0) for sx,sz in((1,1),(-1,1),(-1,-1),(1,-1))]; c1=[(mx+sx*r1,mz+sz*r1) for sx,sz in((1,1),(-1,1),(-1,-1),(1,-1))]
    for i in range(4):
        a,b,c,d=c0[i],c0[(i+1)%4],c1[(i+1)%4],c1[i]; quad([G(b[0],my+y0,b[1]),G(a[0],my+y0,a[1]),G(d[0],my+y1,d[1]),G(c[0],my+y1,c[1])],WO,.6,[(0,0),(2*r0,0),(2*r0,2),(0,2)]); quad([G(a[0],my+y0,a[1]),G(b[0],my+y0,b[1]),G(mx,my+y0+.05,mz)],WO,.3,[(0,0),(1,0),(1,1)])
slab((mx+1.5,mz),(mx-1.5,mz),my+1.4,my+2.05,3.0,WO,.01,1)
# old uphill watch post on the ridge
# rubble at wall feet
for k in range(260):
    x=random.uniform(-58,52); z=random.uniform(-28,24); s=random.lognormvariate(-1.35,.5); c=G(x,fy(x)+s*.25,z); t=random.random(); ang=random.random()*6; vs=[]
    for q in range(8): v=Vector(((q&1)-.5,((q>>1)&1)-.5,((q>>2)&1)*.8-.4)); v=Vector((v.x+random.uniform(-.2,.2),v.y+random.uniform(-.2,.2),v.z+random.uniform(-.15,.15)))*s*1.5; vs.append(c+Vector((v.x*math.cos(ang)-v.y*math.sin(ang),v.x*math.sin(ang)+v.y*math.cos(ang),v.z)))
    for f in((0,2,3,1),(4,5,7,6),(0,1,5,4),(2,6,7,3),(0,4,6,2),(1,3,7,5)): quad([vs[i] for i in f],4,t,[(vs[i].x,vs[i].y+vs[i].z) for i in f])
# white letters on the south curtain
cu=bpy.data.curves.new("t","FONT"); cu.body="KHARPHOCHO"; cu.size=2.35; cu.extrude=.05; cu.space_character=1.22; cu.resolution_u=3; to=bpy.data.objects.new("t",cu); bpy.context.collection.objects.link(to); bpy.context.view_layer.update()
tm=bpy.data.meshes.new_from_object(to.evaluated_get(bpy.context.evaluated_depsgraph_get())); lx=[v.co.x for v in tm.vertices]; k0=(S1[0]+S0[0])/2-(max(lx)+min(lx))/2-1.5; zL=lambda x:S0[1]+(S1[1]-S0[1])*(x-S0[0])/(S1[0]-S0[0])
for p in tm.polygons:
    v=[tm.vertices[i].co for i in p.vertices]; quad([G(k0+c.x,fy(k0+c.x)+3.1+c.y,zL(k0+c.x)+1.15+.60+c.z) for c in v],WH,2.0,[(c.x*.1,c.y*.1) for c in v])
for k in range(11):
    x=k0+min(lx)+(max(lx)-min(lx))*k/10; slab((x+.03,zL(x)+1.6),(x-.03,zL(x)+1.6),fy(x)+2.6,fy(x)+5.6,.05,15,0,9)
bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0008)
me=bpy.data.meshes.new("fort"); bm.to_mesh(me); ob=bpy.data.objects.new("fort",me); bpy.context.collection.objects.link(ob); bpy.data.objects.remove(to)
for n in("Cube","Light"): 
    if n in bpy.data.objects: bpy.data.objects.remove(bpy.data.objects[n])
# ground stand-in for occlusion and preview
g=bmesh.new(); bmesh.ops.create_grid(g,x_segments=60,y_segments=60,size=110); 
for v in g.verts:
    x,z=v.co.x,-v.co.y; dx=max(-62-x,0,x-58); dz=max(-36-z,0,z-28); d=math.hypot(dx,dz); v.co.z=fy(x)-1.1*max(0,d-2)+noise.noise(v.co*.12)*min(d*.2,3)
gm=bpy.data.meshes.new("g"); g.to_mesh(gm); go=bpy.data.objects.new("g",gm); bpy.context.collection.objects.link(go)
# occlusion: 40 cosine-weighted rays per vertex against the fort and the ground stand-in
from mathutils.bvhtree import BVHTree
dg=bpy.context.evaluated_depsgraph_get(); trees=[BVHTree.FromObject(ob,dg),BVHTree.FromObject(go,dg)]; RAY=[]
for k in range(40): u=(k+.5)/40; ph=k*2.39996; r_=math.sqrt(u); RAY.append((r_*math.cos(ph),r_*math.sin(ph),math.sqrt(1-u)))
occ={}
for p in me.polygons:
    n=p.normal; t_=n.orthogonal().normalized(); b_=n.cross(t_); pc=p.center
    for vi in p.vertices:
        o_=me.vertices[vi].co.lerp(pc,.06)+n*.04; hit=0
        for x_,y_,z_ in RAY:
            d_=t_*x_+b_*y_+n*z_; ds=[h[3] for h in(T.ray_cast(o_,d_,7) for T in trees) if h[0]]
            if ds: hit+=1-(min(ds)/7)**.7
        occ[(p.index,vi)]=1-hit/40
bpy.context.view_layer.objects.active=ob
L_=me.attributes["layer"].data; T_=me.attributes["tint"].data; out=me.color_attributes.new("Color","BYTE_COLOR","CORNER"); acc={}
for p in me.polygons:
    for i in p.loop_indices: v=me.loops[i].vertex_index; a=occ[(p.index,v)]; out.data[i].color=(max(.12,a),(L_[p.index].value+.5)/16,min(1,T_[p.index].value/2),1)
me.color_attributes.active_color=me.color_attributes["Color"]; me.color_attributes.render_color_index=0
_a=[c.color[0] for c in me.color_attributes["Color"].data]; print("AO",min(_a),sum(_a)/len(_a)); assert max(_a)>.5
print("TRIS",sum(len(p.vertices)-2 for p in me.polygons))
bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True); bpy.ops.export_scene.gltf(filepath="/content/job/out/kharpocho.glb",use_selection=True,export_materials="NONE",export_vertex_color="ACTIVE",export_normals=True)
