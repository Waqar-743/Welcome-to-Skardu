"""Run tools/colab/job.py peoplecloth tools/assets/people/drape.py --blender --out build/drape"""
import bpy as B, json
from math import *
from mathutils.kdtree import KDTree
B.ops.wm.read_factory_settings(use_empty=True)
scene=B.context.scene
def mesh(name,v,f):
 m=B.data.meshes.new(name);m.from_pydata(v,[],f);m.update()
 o=B.data.objects.new(name,m);scene.collection.objects.link(o)
 for p in m.polygons:p.use_smooth=True
 return o
def activate(o):
 B.ops.object.select_all(action='DESELECT');o.select_set(True);B.context.view_layer.objects.active=o
pieces=[]
# Relaxed rig envelopes in metres, circumference allowances vary along each pattern.
def pattern(name,rows,n,count,ease):
 v=[];body=[];weights=[];faces=[];uv=[];pins=[]
 for j in range(count+1):
  h=rows[0][0]+(rows[-1][0]-rows[0][0])*j/count
  a,b=next((a,b) for a,b in zip(rows,rows[1:]) if h<=b[0]+1e-6)
  w,d,x,z=[l+(r-l)*(h-a[0])/(b[0]-a[0]) for l,r in zip(a[1:],b[1:])]
  for i in range(n+1):
   u=2*pi*i/n
   if name=='shirt':u+=pi/2+(.055*(1-2*i/n)*max(0,(.91-h)/.42))
   if name=='shawl':u=pi+(.6 if h<1.47 else .83)*min(1,(1.756-h)*11)+(2*pi-2*(.6 if h<1.47 else .83)*min(1,(1.756-h)*11))*i/n
   s=sin(u);c=cos(u)
   amount=ease*min(1,.24+(rows[-1][0]-h)*6)
   body.append(((w-amount)*s+x,-z-(d-amount)*c,h))
   k=3 if x<0 else 7
   if name=='shirt' and h<.91:k=3 if s<0 else 7;wt=(0,k,min(.98,(.91-h)*4))
   elif name=='shirt':wt=(0,1,(h-.94)/.26)
   elif name=='shawl':wt=(1,2,(h-1.41)/.13)
   elif name=='leg':wt=(k,k+1,(.54-h)/.16) if h<.7 else (k,0,(h-.81)/.15)
   else:wt=(k+2,k+3,(1.16-h)/.15) if h<1.26 else (k+2,1,(h-1.39)/.08)
   weights.append((*wt[:2],max(0,min(1,wt[2]))))
   r=.004*sin(4*u+h*1.7)*min(1,amount*60)
   v.append(((w+r)*s+x,-z-(d+r)*c,h))
   idx=len(v)-1
   if j>=count-2 or (name=='sleeve' and j<2):pins.append(idx)
   uv.append(((len(pieces)%3+.02+.96*i/n)/3,(len(pieces)//3+.02+.96*j/count)/2))
   if i and j and not(name=='shirt' and i==n//2 and h<.91):
    faces.append((idx-n-2,idx-n-1,idx,idx-1))
 o=mesh(name,v,faces);col=mesh('form',body,faces)
 col.modifiers.new('body','COLLISION');col.collision.thickness_outer=.004
 g=o.vertex_groups.new(name='seams');g.add(pins,1,'REPLACE')
 layer=o.data.uv_layers.new()
 for l in o.data.loops:layer.data[l.index].uv=uv[l.vertex_index]
 if name!='shawl':
  activate(o);B.ops.object.mode_set(mode='EDIT');B.ops.mesh.select_all(action='SELECT');B.ops.mesh.remove_doubles(threshold=.0001);B.ops.object.mode_set(mode='OBJECT')
 mod=o.modifiers.new('drape','CLOTH');cfg=mod.settings;cfg.vertex_group_mass=g.name;cfg.quality=7;cfg.mass=.23;cfg.bending_stiffness=2
 mod.collision_settings.distance_min=.004
 pieces.append((name,o,col,body,weights))
pattern('shirt',[(.49,.242,.177,0,0),(.87,.216,.16,0,0),(1.09,.174,.124,0,0),(1.28,.19,.127,0,0),(1.38,.212,.106,0,0),(1.435,.129,.081,0,0),(1.459,.072,.072,0,0)],56,48,.032)
for s in [-1,1]:
 pattern('leg',[(.075,.069,.084,.114*s,0),(.137,.083,.102,.114*s,0),(.19,.077,.09,.112*s,0),(.41,.099,.107,.105*s,-.01),(.69,.113,.141,.1*s,0),(.94,.093,.12,.09*s,0)],28,38,.029)
 pattern('sleeve',[(.805,.045,.05,.279*s,-.052),(.86,.047,.053,.278*s,-.044),(1.066,.059,.065,.26*s,.013),(1.31,.068,.078,.219*s,0),(1.385,.068,.076,.193*s,0),(1.429,.037,.049,.164*s,0)],28,32,.014)
pattern('shawl',[(1.16,.265,.192,0,0),(1.35,.274,.179,0,0),(1.43,.226,.155,0,0),(1.53,.124,.122,0,0),(1.666,.112,.13,0,-.01),(1.724,.086,.1,0,-.01),(1.756,.013,.015,0,0)],42,32,.018)
for frame in range(1,13):
 scene.frame_set(frame);B.context.view_layer.update()
result=[];high=[];low=[]
for name,o,col,body,weights in pieces:
 activate(o);B.ops.object.modifier_apply(modifier='drape')
 B.data.objects.remove(col,do_unlink=True)
 hi=o.copy();hi.data=o.data.copy();scene.collection.objects.link(hi);high.append(hi)
 hi.modifiers.new('smooth','SUBSURF').render_levels=1
 mod=o.modifiers.new('budget','DECIMATE');mod.ratio=.29
 B.ops.object.modifier_apply(modifier=mod.name);low.append(o)
 tree=KDTree(len(body))
 for i,p in enumerate(body):tree.insert(p,i)
 tree.balance();m=o.data;m.calc_loop_triangles()
 pts=[];idx={}
 for tri in m.loop_triangles:
  for l in tri.loops:
   i=m.loops[l].vertex_index;p=m.vertices[i].co
   key=(i,*m.uv_layers.active.data[l].uv)
   if key not in idx:
    idx[key]=len(idx);pts.append([p.x,p.z,-p.y,*weights[tree.find(p)[1]],key[1],1-key[2]])
 result.append([name,pts,[[idx[(m.loops[l].vertex_index,*m.uv_layers.active.data[l].uv)] for l in t.loops] for t in m.loop_triangles]])
json.dump(result,open('out/pattern.json','w'))
def join(items):
 activate(items[0])
 for item in items:item.select_set(True)
 B.ops.object.join();return items[0]
hi=join(high);lo=join(low)
scene.render.engine='CYCLES';scene.cycles.samples=3
mat=B.data.materials.new('cotton');mat.use_nodes=True;lo.data.materials.append(mat)
node=mat.node_tree.nodes.new('ShaderNodeTexImage');mat.node_tree.nodes.active=node
activate(lo);hi.select_set(True)
for mode in ['NORMAL','AO']:
 im=B.data.images.new(mode,1024,1024);im.colorspace_settings.name='Non-Color';node.image=im
 B.ops.object.bake(type=mode,use_selected_to_active=True,cage_extrusion=.012,max_ray_distance=.026,margin=5)
 im.filepath_raw='/content/job/out/'+mode+'.png';im.file_format='PNG';im.save()
hi.hide_render=True
scene.world=B.data.worlds.new('sky');scene.world.color=(.5,.55,.65)
B.ops.object.light_add(type='SUN',rotation=(.6,.5,.4));B.context.object.data.energy=2
B.ops.object.camera_add();cam=scene.camera=B.context.object
scene.render.resolution_x=scene.render.resolution_y=640
from mathutils import Vector
for i,a in enumerate([0,1.57,3.14,.35]):
 cam.location=(sin(a)*3,cos(a)*3,1.4);cam.data.lens=95 if i==3 else 54
 cam.rotation_euler=(Vector((0,0,1.28 if i==3 else .93))-cam.location).to_track_quat('-Z','Y').to_euler()
 scene.render.filepath='/content/job/out/view%d.png'%i;B.ops.render.render(write_still=True)

