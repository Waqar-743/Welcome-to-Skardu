extends SceneTree
## Exercise the actual menu and world lifetime with the two installed maps.
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _legacy(race, track) -> void:
	# Check names as well as the old binary frame and checkpoint layout.
	race.rivals=0
	race.index=0
	race.laps=1
	race.difficulty=1
	race.weather=0
	check(race.save_path()=="user://trial_jeep_clear_1_1.sar","Changed Sarfaranga trial key")
	check(race.legacy_path()=="user://stage_jeep_clear.sar","Changed original trial key")
	var legacy=race.Replay.new()
	var file="user://test_maps_legacy.sar"
	for i in track.checkpoints.size(): legacy.splits.append(i+1.)
	legacy.record(1.,0.,PackedFloat32Array([1,2,3,0,0,0,1,0,0]))
	legacy.save(file)
	var read=race.Replay.new()
	check(read.restore(file,track.checkpoints.size()) and read.sample(.5)[2]==3.,"Legacy ghost stream")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	race.records.set_value("records","trial_jeep_clear_1_1.sar",Vector2(214.5,214.5))
	race.read_best()
	check(race.menu_best==214.5 and race.menu_lap==214.5,"Legacy best")
	check(race.save_path("deosai")=="user://deosai_trial_jeep_clear_1_1.sar","Separate trial ghost")
	race.rivals=5
	check(race.save_path()=="user://race_jeep_clear_1_1.sar","Changed Sarfaranga race key")


func _run() -> void:
	await process_frame
	var world=root.get_node("World")
	var track=root.get_node("Track")
	if not world.installed("deosai"):
		push_error("Install both maps before testing switching")
		quit(1)
		return
	var settings="user://rally.cfg"
	var had=FileAccess.file_exists(settings)
	var previous=FileAccess.get_file_as_bytes(settings) if had else PackedByteArray()
	var main=load("res://main.tscn").instantiate()
	root.add_child(main)
	var reference={}
	var initial=world.map_id
	# Prime shared shaders, fonts and script caches by visiting each world once.
	# Compare ten subsequent changes against the warmed copy of the same map.
	for turn in 14:
		while main.changing or main.race.opening or world.focus_pending: await process_frame
		for frame in 90: await process_frame
		var key=world.map_id
		check(get_nodes_in_group("rally_control").size()==1,"Leaked race director")
		check(track.length==world.map_data.length and track.points.size()*track.step==track.length,"Stale geometry")
		check(is_instance_valid(world.focus) and world.focus==main.race.preview,"Stale focus")
		check(track.mask_texture()!=null and world.fine_texture()!=null,"Missing GPU textures")
		var saved=ConfigFile.new()
		check(saved.load(settings)==OK and saved.get_value("last","map","")==key,"Remember map")
		if turn>0: check(main.race.difficulty==2,"Remember Hard across maps")
		main.race.row=3
		for i in 2-main.race.difficulty: main.race.handle(KEY_RIGHT)
		check(saved.load(settings)==OK and saved.get_value("last","difficulty",-1)==2,"Save difficulty")
		var nodes=get_node_count()
		var objects=Performance.get_monitor(Performance.OBJECT_COUNT)
		var bytes=OS.get_static_memory_usage()
		print("switch ",turn," ",key," nodes=",nodes," objects=",objects," bytes=",bytes)
		if turn>=4:
			var before: Array=reference[key]
			check(nodes==before[0],"Node count changed on "+key)
			# Allow allocator bookkeeping and small timing jitter in UI and audio.
			check(bytes<=before[1]+262144,"Static memory grew on "+key)
			check(objects<=before[2]+8,"Live object count grew on "+key)
		elif turn>=2:
			reference[key]=[nodes,bytes,objects]
		if turn==13: break
		if key=="sarfaranga" and turn<2: _legacy(main.race,track)
		var old=weakref(main.view)
		var expected="sarfaranga" if key=="deosai" else "deosai"
		main.race.handle(KEY_M)
		main.race.handle(KEY_RIGHT if expected=="deosai" else KEY_LEFT)
		check(main.race.screen=="maps","Map chooser")
		main.race.handle(KEY_ENTER)
		for frame in 120:
			await process_frame
			if world.map_id==expected: break
		check(world.map_id==expected and old.get_ref()==null,"Old world survived")
	check(world.map_id!=initial,"Failed to alternate maps")
	# Let the mixer release the menu loop before tearing down the last world.
	main.race.audio.shutdown()
	await create_timer(.3).timeout
	main.free()
	if had:
		var f=FileAccess.open(settings,FileAccess.WRITE)
		f.store_buffer(previous)
		f.close()
	else: DirAccess.remove_absolute(ProjectSettings.globalize_path(settings))
	print("Map failures ",failures)
	quit(int(failures>0))
