extends SceneTree
## Render the same camera with and without event props. Isolate from terrain
## streaming for measurements. The separate in-game pictures include terrain.
func _initialize():
	check.call_deferred()

func measure():
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	return Vector2i(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func check():
	await process_frame
	var world=root.get_node("World")
	var track=root.get_node("Track")
	var weather=root.get_node("Weather")
	var cam=Camera3D.new()
	root.add_child(cam)
	cam.fov=65
	cam.far=40000
	root.add_child(load("res://world/sky.gd").new())
	var event=load("res://event/event.tscn").instantiate()
	root.add_child(event)
	for i in 3:
		world.apply_quality(i)
		print("Quality ",i," people ",event.sprites.visible_instance_count+event.officials.size())
	world.apply_quality(1)
	event.cloth.set_shader_parameter("seconds",183.27)
	var maximum=Vector2i.ZERO
	for shot in [[4968,0,0,0],[4990,0,0,0],[0,0,0,0],[20,0,-90,0],[24,-8,-30,0],[38,4,70,0],[42,-2,180,0],[90,0,180,0],[2130,0,65,0],[2480,0,90,0],[4130,0,0,0],[4400,0,0,0],[4968,0,0,1],[19,0,90,1]]:
		var t=track.pose_at(shot[0],shot[1])
		var d=(-t.basis.z).rotated(Vector3.UP,-deg_to_rad(shot[2]))
		cam.look_at_from_position(t.origin+Vector3.UP*1.7,t.origin+Vector3.UP*1.73+d)
		weather.set_mode("rain" if shot[3] else "clear")
		event.visible=true
		var a=await measure()
		event.visible=false
		var b=await measure()
		print("Event ",shot," calls/tris ",a-b)
		maximum=maximum.max(a-b)
	print("Maximum ",maximum)
	quit(int(maximum.x>30 or maximum.y>150000))
