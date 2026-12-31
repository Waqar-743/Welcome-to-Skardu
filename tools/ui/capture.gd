extends SceneTree
## From the checkout on the test rig: godot --path game --fixed-fps 30 --resolution 1366x768
## -s /content/p/tools/ui/capture.gd -- --shots=/content/after --weather=clear

const BASE = Vector2i(1366,768)
const WINDOWS = [Vector2i(1280,720),Vector2i(1000,800),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(1280,600)]
var folder = "/content/after"
var race
var failures = 0

func _initialize():
	run.call_deferred()

func check(ok, message):
	if not ok:
		failures += 1
		push_error(message)

func frames(n):
	for i in n: await RenderingServer.frame_post_draw

func shot(tag, size=BASE):
	if root.size != size:
		root.size = size
		await frames(2)
	if race.screen in race.hud.LAYOUT or race.screen=="replay":
		await frames(ceili(30*(Settings.PAGE_STEP*5+Settings.PAGE_RISE)))
	await frames(5)
	var img = root.get_texture().get_image()
	check(img.get_size()==size, "Expected %s, got %s"%[size,img.get_size()])
	var name = "%s_%dx%d.jpg"%[tag,size.x,size.y]
	check(img.save_jpg(folder.path_join(name),.96)==OK, name)
	print("SHOT ", name)
	if race.screen in race.hud.LAYOUT:
		var original = race.row
		var old_hover = race.hud.hover
		for i in race.hud.rows(race.screen):
			var hover = InputEventMouseMotion.new()
			hover.position = race.hud.get_global_transform_with_canvas()*race.hud.row_rect(race.screen,i).get_center()
			race._input(hover)
			check(race.row==i, "Hover "+name)
		race.row = original
		race.hud.hover = old_hover

func stats(tag):
	# Measure the HUD separately so streamed terrain and weather don't skew comparisons.
	root.disable_3d = true
	await frames(3)
	print("HUD ",tag," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	root.disable_3d = false

func run():
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="): folder = arg.trim_prefix("--shots=")
	DirAccess.make_dir_recursive_absolute(folder)
	var track = root.get_node("Track")
	var weather = root.get_node("Weather")
	# Main instantiates race/race.tscn alongside the actual stage, lighting and sky.
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	race = main.get_node("Race")
	race.set_physics_process(false)
	race.set_process_input(false)
	while race.opening: await frames(1)
	await shot("menu")
	await stats("menu")
	for size in WINDOWS: await shot("menu",size)
	for i in [1,2,3,5]:
		race.row = i
		await shot("menu%d"%i)
		if i==5:
			race.handle(KEY_RIGHT)
			await shot("menu_rain")
			race.handle(KEY_LEFT)
	race.handle(KEY_K)
	await shot("controls")
	race.handle(KEY_ESCAPE)
	race.switch("settings")
	await shot("settings")
	await shot("settings",Vector2i(1000,800))
	race.switch("menu")
	race.rivals = 3
	race.start()
	while race.screen!="loading" or race.dip>0.: await frames(1)
	await shot("stage")
	while race.stage_progress<.5: await frames(1)
	await shot("stage_mid")
	while race.stage_progress<1.: await frames(1)
	await shot("stage_ready")
	race.tick(.01)
	while race.screen!="sweep" or race.dip>0.: await frames(1)
	await shot("dolly")
	race.tick(Settings.DOLLY_TIME*.5)
	await shot("dolly_mid")
	race.tick(Settings.DOLLY_TIME)
	await shot("count")
	for size in WINDOWS: await shot("count",size)
	await frames(3)
	if "hint_left" in race.hud: check(race.hud.hint_left==0., "Unexpected warmup hint")
	race.switch("drive")
	await shot("go")
	race.field.clock = 4.
	race.elapsed = 4.
	await shot("hud")
	await shot("hud",Vector2i(1000,800))
	race.route.missed = true
	race.route.uncounted = true
	await shot("warnings")
	race.route.missed = false
	race.route.uncounted = false
	await stats("drive")
	race.hud.driving._report("DRIFT   27°    34 pts")
	await shot("drift")
	race.hud.driving._report("AIR    0.56 s")
	await shot("air")
	race.hud.driving.hold=0.
	race.hud.driving.reading.hide()
	race.camera.next_mode()
	await shot("hint")
	await stats("hint")
	if "hint_left" in race.hud:
		for mode in [2,3,4,0]:
			race.camera.next_mode()
			race.hud._process(.01)
			check(race.hud.last_mode==mode and race.hud.hint_left==Settings.CAMERA_HINT, "View timer")
			race.hud._process(Settings.CAMERA_HINT+.01)
			check(race.hud.hint_left==0., "View timer did not expire")
		race.camera.next_mode()
	race.back = "drive"
	race.switch("pause")
	await shot("pause")
	await stats("pause")
	race.switch("wreck")
	await shot("wreck")
	race.rank = 1
	race.standings = race.field.results(race)
	race.switch("result")
	await shot("classification")
	race.standings[0].best = 172.21
	race.standings[0].penalty = 3
	await shot("classification_times")
	race.rivals = 0
	race.laps = 1
	race.elapsed = 172.38
	race.penalty = 5
	race.run.splits = PackedFloat32Array([14.02,28.76,48.66,63.18,79.21,94.04,114.46,135.67,152.54,172.38])
	race.pb.splits = PackedFloat32Array([14.42,28.42,48.07,63.18,79.55,94.29,114.66,135.08,151.72,170.93])
	race.pb.best = race.pb.splits[-1]
	race.diff = race.elapsed-race.pb.best
	await shot("result")
	await stats("result")
	for size in WINDOWS: await shot("result",size)
	race.weather = 1
	weather.set_mode("rain")
	await frames(5)
	await shot("rain")
	race.weather = 2
	weather.set_mode("snow")
	race.record = true
	race.pb.splits[-1] = 174.89
	race.pb.best = race.pb.splits[-1]
	race.diff = race.elapsed-race.pb.best
	await frames(5)
	await shot("record_snow")
	race.pb = race.Replay.new()
	await shot("first")
	race.weather = 0
	weather.set_mode("clear")
	for i in 451:
		var t = i/15.
		var s = t*27.
		race.car.transform = track.pose_at(s).translated_local(Vector3.UP*.65)
		race.run.record(t,s,race.car.ghost_state())
	race.watch(true)
	race.show.choice = 3
	race.show.skip(2.)
	await frames(6)
	await shot("replay")
	await stats("replay")
	race.show.set_process(false)
	if "hint_left" in race.hud:
		check(race.hud.hint_left>0. and race.hud.help_left>0., "Missing replay cue")
		race.hud._process(Settings.SHOT_HINT)
		check(race.hud.hint_left==0. and race.hud.help_left>0., "Replay cue expiry")
	race.hud._process(Settings.REPLAY_GUIDE+.1)
	race.show.skip(6.1)
	race.show._process(.033)
	if "help_left" in race.hud: check(race.hud.help_left==0., "Replay keys expiry")
	await shot("replay_late")
	await stats("replay_late")
	race.show.choice = 6
	race.show.cut()
	race.show._process(.033)
	await shot("drone")
	if "hint_left" in race.hud: check(race.hud.hint_left>0. and race.hud.help_left==0., "Director cut")
	race.watch(false)
	race.audio.shutdown()
	# Let the Dummy audio driver release the looping vehicle streams before exit.
	for player in main.find_children("*","AudioStreamPlayer",true,false): player.stop()
	main.queue_free()
	await frames(2)
	var end=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end: await process_frame
	print("UI failures ",failures)
	quit(int(failures>0))
