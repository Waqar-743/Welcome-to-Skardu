extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var layouts = preload("res://props/characters/groups.gd").arrangements()
	assert(layouts.size() >= 6 and layouts.size() <= 8)
	for layout in layouts:
		for slot in layout:
			assert(slot.offset is Vector3 and slot.yaw is float)
			assert(slot.needs_bench == (slot.pose == &"sit"))
	var camera=Camera3D.new()
	root.add_child(camera)
	var crowd=[]
	for i in 22:
		var v=load("res://props/characters/villager.tscn").instantiate()
		v.setup(i,[&"elder",&"shopkeeper",&"mechanic",&"student",&"farmer",&"guide",&"polo_player"][i%7])
		root.add_child(v)
		v.set_process(false)
		v.play(&"walk")
		v.position=Vector3(i%6,0,-5-i*.5)
		var mesh=v.person.near_mesh
		assert(mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM2]!=null)          # mouth shape
		assert(mesh.get_surface_count()==1)
		assert(mesh.surface_get_array_index_len(0)<=60000)
		assert(v.person.mid_mesh.surface_get_array_index_len(0)<=15000)
		assert(v.person.distant.surface_get_array_index_len(0)<=3600)
		crowd.append(v)
	for distance in [-1, 0, 1, 35]:
		for i in crowd.size():
			crowd[i].play([&"idle",&"stand_shop",&"talk",&"sit",&"walk"][i%5] if distance == 1 else &"walk")
			crowd[i].position = Vector3((i%6 - 2.5) * .65,0,-1.5 - floori(i/6.)*.7) if distance < 0 else Vector3(i%6,0,-5-i*.5)
			crowd[i].last = crowd[i].position
		camera.position.z=distance
		var start=Time.get_ticks_usec()
		for k in 240:
			for v in crowd:
				v.position.z += (.02 if k % 90 < 45 else -.02) if distance < 0 else -.02
				v._process(1./60)
				v.person.rig.force_update_all_bone_transforms()
		print("22 actors CPU ms per tick at offset ",distance," ",(Time.get_ticks_usec()-start)/240000.)
	quit()
