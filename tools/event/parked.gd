extends SceneTree
## Compile original traffic GLBs to two static meshes. Texture 1 on the lorry
## is the hand painted enamel. Store other surfaces with negative UV.x.
func _initialize():
	for vehicle in ["lorry","commuter"]:
		var batch=SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		var truck=vehicle=="lorry"
		emit(batch,vehicle,[Vector3.ZERO])
		var wheels=[]
		for z in ([-2.56,1.527,2.701] if truck else [-.68,.68]):
			for x in ([-.995,.995] if truck else [0]): wheels.append(Vector3(x,.524 if truck else .32,z))
		emit(batch,"heavy_tire" if truck else "bike_tire",wheels)
		batch.index()
		var m=batch.commit()
		var lod=ImporterMesh.new()
		lod.add_surface(Mesh.PRIMITIVE_TRIANGLES,m.surface_get_arrays(0))
		lod.generate_lods(60.,25.,[])
		var out=lod.get_mesh()
		print(vehicle,out.get_aabb(),out.get_faces().size()/3)
		ResourceSaver.save(out,"res://event/"+vehicle+".res",ResourceSaver.FLAG_COMPRESS)
	quit()

func emit(batch,id,offsets):
	var d=GLTFDocument.new()
	var state=GLTFState.new()
	state.handle_binary_image=GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	assert(d.append_from_file("/content/p/tools/event/input/"+id+".glb",state)==OK)
	var root3d=d.generate_scene(state)
	var node=root3d.find_children("*","MeshInstance3D",true,false)[0]
	var m=node.mesh
	for j in m.get_surface_count():
		var a=m.surface_get_arrays(j)
		for p in offsets:
			for i in a[Mesh.ARRAY_INDEX]:
				batch.set_color(a[Mesh.ARRAY_COLOR][i])
				batch.set_normal(a[Mesh.ARRAY_NORMAL][i])
				batch.set_uv(a[Mesh.ARRAY_TEX_UV][i] if id=="lorry" and j==3 else Vector2(-1,0))
				batch.add_vertex(a[Mesh.ARRAY_VERTEX][i]+p)
	root3d.free()
