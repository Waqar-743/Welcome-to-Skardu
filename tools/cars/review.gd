extends SceneTree
## Combined look after an update: driver at several distances, cars, replay views. /content/godot --path game --resolution 1280x720 --fixed-fps 30 -s ../tools/cars/review.gd
var cam := Camera3D.new()
func _initialize() -> void: run.call_deferred()
func shot(label: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("/content/review/%s.jpg"%label,.93)
	print(label," calls ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
func run() -> void:
	DirAccess.make_dir_recursive_absolute("/content/review")
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 120: await process_frame
	var race = get_first_node_in_group("rally_control")
	await shot("menu")
	race.row=1
	for i in race.vehicles.size():
		race.index=i
		race.preview.select(i)
		race.preview.angle=2.35
		await shot("card_"+str(race.vehicles[i].id))
	race.index=0
	race.auto=true
	race.start()
	for i in 500:
		await process_frame
		if race.screen=="drive" and race.car.speed_kmh()>70.: break
	print("screen ",race.screen," kph ",race.car.speed_kmh())
	await shot("chase")
	race.camera.mode=4
	await shot("onboard")
	race.camera.mode=2
	await shot("cockpit")
	race.camera.mode=0
	race.car.freeze=true
	root.add_child(cam)
	race.hud.hide()
	cam.current=true
	race.camera.set_process(false)
	for d: float in [2.2,4.5,9.,18.,40.]:
		var t: Transform3D = race.car.global_transform
		cam.fov=40.
		cam.look_at_from_position(t*Vector3(d,1.0,-d*.25),t*Vector3(.3,.6,0))
		for on: bool in [true,false]:
			race.car.model.driver.visible=on
			await shot("side_%s_%s"%[d,"with" if on else "without"])
		race.car.model.driver.show()
	quit()
