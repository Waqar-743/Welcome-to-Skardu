extends SceneTree
## In-engine review on the complete stage. Each camera is given time to stream.
var world
var track
var weather
var camera
var race
func _initialize():
	gallery.call_deferred()

func photo(title):
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/content/round2/"+title+".jpg",.93)
	print("SHOT ",title)

func gallery():
	await process_frame
	world=root.get_node("World")
	track=root.get_node("Track")
	weather=root.get_node("Weather")
	var stage=load("res://main.tscn").instantiate()
	root.add_child(stage)
	race=get_first_node_in_group("rally_control")
	for i in 90: await process_frame
	race.handle(KEY_DOWN)
	await photo("vehicle")
	race.handle(KEY_RIGHT)
	race.handle(KEY_RIGHT)
	await photo("pickup")
	race.handle(KEY_DOWN)
	race.handle(KEY_RIGHT)
	await photo("weather")
	race.handle(KEY_RIGHT)
	await photo("snow")
	race.hud.hide()
	race.preview.hide()
	camera=Camera3D.new()
	camera.far=40000
	camera.fov=57
	root.add_child(camera)
	camera.current=true
	world.set_focus(camera)
	var event=stage.get_node("Event")
	for shot in [
		["gate",4981,0,1.8,0,6],["spectators",8,-6,1.42,-88,-1],
		["rain",19,6,1.6,90,-1,"rain"],["stall",22,-13,1.52,-90,0],
		["front",11,0,1.8,-22,0],["truck",44,10,1.7,60,1],
		["parked",38,-9,1.55,-84,0],["bikes",28,11,1.5,61,-4],
		["flag",491,3,1.7,12,1],["river",435,3,1.7,65,0],
		["dunes",2480,5,1.6,90,-3],["rug",2480,5,1.5,90,0,"snow"],
		["hairpin",4266,3,1.6,69,0],["rear",19,23,1.5,-90,0]]:
		weather.set_mode(shot[6] if shot.size()>6 else "clear")
		var t=track.pose_at(shot[1],shot[2])
		var d=(-t.basis.z).rotated(Vector3.UP,-deg_to_rad(shot[4]))
		d.y=tan(deg_to_rad(shot[5]))
		var p=t.origin+Vector3.UP*shot[3]
		camera.look_at_from_position(p,p+d)
		camera.reset_physics_interpolation()
		for i in 17: await process_frame
		await photo(shot[0])
	race.audio.shutdown()
	await create_timer(.3).timeout
	quit()
