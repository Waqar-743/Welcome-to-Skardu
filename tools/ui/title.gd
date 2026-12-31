extends SceneTree
## Takes the menu picture, game/web/loading.jpg, from the running game. godot --path game --resolution 1920x1080 -s ../tools/ui/title.gd
func _initialize():
	run.call_deferred()

func run():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	root.get_node("World").apply_quality(2)
	var race = get_first_node_in_group("rally_control")
	race.hud.hide()
	race.preview.locked = true
	root.size = Vector2i(1920,1080)
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.0
	race.index = 0
	race.weather = 0
	root.get_node("Weather").set_mode(&"clear")
	race.preview.opening(0)
	for i in 200: await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	if image.get_width()*9!=image.get_height()*16:
		push_error("Title requires a 16 by 9 viewport")
		quit(1)
		return
	var saved = image.save_jpg("/content/title.jpg",.93)
	# Print the matching inline preview for the next shell refresh.
	image.resize(40,22,Image.INTERPOLATE_LANCZOS)
	var uri = "data:image/webp;base64,"+Marshalls.raw_to_base64(image.save_webp_to_buffer(false,.5))
	if uri.length()<2048: print("PREVIEW ",uri)
	quit(int(saved!=OK))
