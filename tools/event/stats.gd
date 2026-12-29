extends SceneTree
func _initialize():
	check.call_deferred()
func check():
	await process_frame
	for name in ["vehicles/jeep_still","vehicles/jeep_lod","vehicles/pickup_lod","vehicles/tyre_lod","props/characters/person12","props/characters/person22"]:
		var m=load("res://"+name+".res")
		print(name," ",m.get_aabb()," surfaces ",m.get_surface_count()," tris ",m.get_faces().size()/3)
	quit()
