extends SceneTree
# Run from game with --resolution 1024x1024 -s ../tools/track/panorama.gd
func _initialize() -> void:
	_capture.call_deferred()

func _capture() -> void:
	await process_frame
	var track := root.get_node("Track")
	var weather := root.get_node("Weather")
	root.add_child(load("res://world/world_view.gd").new())
	root.add_child(load("res://world/sky.gd").new())
	var camera := Camera3D.new()
	camera.fov = 90
	camera.far = 45000
	root.add_child(camera)
	camera.position = track.pos_at(330) + Vector3.UP * 4
	for mode in ["clear","rain","snow"]:
		weather.set_mode(mode)
		for i in 6:
			var d: Vector3 = [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.UP,Vector3.DOWN][i]
			camera.look_at(camera.position + d, Vector3.BACK if i >= 4 else Vector3.UP)
			for frame in (40 if i == 0 else 3):
				await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/content/%s%d.png" % [mode,i])
	quit()
