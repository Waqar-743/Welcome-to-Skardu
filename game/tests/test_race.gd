extends SceneTree
var fails=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		fails+=1
		push_error(what)

func _run():
	await process_frame
	var track=root.get_node("Track")
	var race=load("res://race/race.tscn").instantiate()
	race.testing=true
	root.add_child(race)
	for key in [KEY_UP,KEY_ENTER,KEY_RIGHT]: race.handle(key)
	check(race.screen=="settings","settings")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_ENTER)
	check(race.screen=="loading","loading")
	race.tick(.01)
	check(race.screen=="sweep","camera sweep")
	race.tick(1.8)
	check(race.screen=="count" and not race.car.controls_enabled,"count")
	race.handle(KEY_ESCAPE)
	check(paused,"pause")
	race.handle(KEY_DOWN)
	race.handle(KEY_DOWN)
	race.handle(KEY_ENTER)
	check(paused and race.screen=="settings","paused settings")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_ESCAPE)
	for i in 179: race.tick(1.0/60)
	check(not race.car.controls_enabled,"early release")
	race.tick(1.0/60)
	check(race.screen=="drive" and race.car.controls_enabled,"release")
	race.advance(4999,0,.02)
	check(race.wrong,"wrong way")
	race.retry()
	race.switch("drive")
	race.path="user://test_event.sar"
	race.advance(510,20,1)
	check(race.missed and race.gate==1,"gate skipped")
	race.reset_car()
	check(race.elapsed==6 and not race.missed,"recovery")
	race.advance(10,31,5)
	check(race.missed,"off course")
	race.retry()
	race.switch("drive")
	var v=31.7
	race.run.record(0,0,race.car.ghost_state())
	for i in range(1,10000):
		var s=i*v/60.0
		race.car.transform=track.pose_at(s)
		race.advance(fposmod(s,5000),0,1.0/60)
		if race.screen=="result": break
	check(race.screen=="result" and race.record,"result")
	check(absf(race.elapsed-5000/v)<.005,"finish")
	for i in race.run.splits.size(): check(absf(race.run.splits[i]-(i+1)*500/v)<.005,"split")
	var g=race.Replay.new()
	check(g.restore(race.path,10),"load")
	if g.best:
		check(g.frames.size()/g.STRIDE==floori(g.best*15)+1,"sampling rate")
		check(absf(g.time_at(4000)-4000/v)<.005,"live delta")
		check(absf(g.time_at(421)-421/v)<.005,"delta after rewind")
		for i in range(1,157):
			var t=i+.031
			var a=g.sample(t)
			check(Vector3(a[0],a[1],a[2]).distance_to(track.pose_at(t*v).origin)<.3,"ghost")
	var f=FileAccess.open(race.path,FileAccess.READ_WRITE)
	f.seek(8)
	f.store_32(1234)
	f.close()
	check(not race.Replay.new().restore(race.path,10),"bad checksum")
	f=FileAccess.open(race.path,FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	check(not race.Replay.new().restore(race.path,10),"corrupt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(race.path))
	var count=race.get_child_count()
	race.handle(KEY_ENTER)
	for i in 20: race.handle(KEY_BACKSPACE)
	check(count==race.get_child_count() and race.screen=="count","retry")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_UP)
	race.handle(KEY_ENTER)
	check(race.screen=="menu" and not paused,"menu return")
	print("Race failures ",fails)
	quit(int(fails>0))
