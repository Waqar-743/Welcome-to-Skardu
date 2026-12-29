extends SceneTree
## Colab-only visual regression proof, independent of terrain streaming.
func _initialize():
	proof.call_deferred()

func proof():
	await process_frame
	var track=root.get_node("Track")
	var weather=root.get_node("Weather")
	var world=root.get_node("World")
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=61
	cam.far=40000
	root.add_child(load("res://world/sky.gd").new())
	var floor_mesh=MeshInstance3D.new()
	floor_mesh.mesh=PlaneMesh.new()
	floor_mesh.mesh.size=Vector2(400,400)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("b79c81")
	floor_mesh.material_override=mat
	floor_mesh.position=track.pos_at(0)-Vector3.UP*.17
	root.add_child(floor_mesh)
	var event=load("res://event/event.tscn").instantiate()
	root.add_child(event)
	var player=Node3D.new()
	root.add_child(player)
	player.position=track.pos_at(0)
	world.set_focus(player)
	var stats={}
	for shot in ["clear","rain","gate","empty"]:
		weather.set_mode("rain" if shot=="rain" else "clear")
		var t=track.pose_at(0,6)
		if shot in ["gate","empty"]:
			t=track.pose_at(-25)
			cam.look_at_from_position(t.origin+Vector3.UP*2,track.pos_at(0)+Vector3.UP*3)
		else:
			var p=event.rows[2].origin
			cam.look_at_from_position(t.origin+Vector3.UP*1.55,p+Vector3.UP)
		event.visible=shot!="empty"
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		stats[shot]=Vector2i(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		if event.visible: root.get_texture().get_image().save_jpg("/content/"+shot+".jpg",.93)
	print("Event increment ",stats.gate-stats.empty)
	quit()
