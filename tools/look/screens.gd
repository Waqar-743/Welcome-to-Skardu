extends SceneTree
## Draws every screen of one map in a debug build. Exported builds hide script errors, so run this before publishing:
## vglrun -d egl0 godot --path game -s tools/look/screens.gd -- --map=deosai --out=/content/screens
var r
var out := "/content/screens"


func _initialize() -> void: run.call_deferred()


func snap(label: String) -> void:
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg"%[out,root.get_node("World").map_id,label],.9)
	print("SCREEN ",label," ",r.screen)


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 60: await process_frame
	r = get_first_node_in_group("rally_control")
	for page: String in ["menu","maps","settings","controls"]:
		if page=="maps": r.open_maps()
		elif page!="menu":
			r.back = "menu"
			r.switch(page)
		await snap(page)
	r.switch("menu")
	r.rivals = 5
	r.laps = 1
	r.difficulty = 1
	r.auto = true
	r.start()
	while r.screen!="count": await process_frame
	await snap("count")
	while r.screen!="drive" or r.car.s>1000. or r.car.s<80.: await process_frame
	await snap("drive")
	r.switch("pause")
	await snap("pause")
	r.switch("drive")
	paused = false
	# Fast forward with the same 1/60 s steps, as in test_rivals.gd.
	Engine.physics_ticks_per_second = 6000
	Engine.max_physics_steps_per_frame = 512
	Engine.time_scale = 100
	while r.screen not in ["result","wreck"]: await process_frame
	Engine.time_scale = 1
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	await snap("result")
	r.watch(true)
	for i in 200: await process_frame
	await snap("replay")
	# Let the audio mixer release streams after the replay closes.
	main.queue_free()
	await create_timer(.3).timeout
	quit()
