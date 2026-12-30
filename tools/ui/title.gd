extends SceneTree
## Takes the menu picture, game/web/loading.jpg, from the running game. godot --path game --resolution 1920x1080 -s ../tools/ui/title.gd
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.get_node("World").apply_quality(2)
	for i in 200: await process_frame
	var race = get_first_node_in_group("rally_control")
	race.hud.hide()
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.0
	for i in 5:
		race.preview.angle = 2.35+(i-2)*.28
		race.preview.frame(0)
		for k in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/content/title%d.jpg"%i,.93)
	quit()
