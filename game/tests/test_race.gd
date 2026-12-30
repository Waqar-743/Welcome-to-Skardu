extends SceneTree
var fails=0

func _initialize():
	_run.call_deferred()

func check(ok,what):
	if not ok:
		fails+=1
		push_error(what)

func mouse(race,x,y,button=0):
	var e
	if button:
		e=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=true
	else:
		e=InputEventMouseMotion.new()
	e.position=race.hud.get_global_transform_with_canvas()*Vector2(x,y)
	race._input(e)

func _run():
	await process_frame
	var track=root.get_node("Track")
	var race=load("res://race/race.tscn").instantiate()
	race.testing=true
	root.add_child(race)
	race.hud.scale=Vector2(.8,.8)
	race.hud.position=Vector2(55,90)
	mouse(race,125,383)
	check(race.row==1,"vehicle hover")
	if race.preview:
		var nodes=race.preview.find_children("*","",true,false).size()
		var model=race.preview.models[0]
		for i in 30:
			mouse(race,461,380,MOUSE_BUTTON_LEFT)
			check(race.index==(i+1)%race.vehicles.size() and race.preview.models[race.index].visible,"vehicle click")
		check(nodes==race.preview.find_children("*","",true,false).size() and model==race.preview.models[0],"preview leak")
		mouse(race,315,380,MOUSE_BUTTON_LEFT)
		mouse(race,433,380,MOUSE_BUTTON_WHEEL_UP)
		check(race.index==0,"previous car")
	mouse(race,420,435,MOUSE_BUTTON_WHEEL_DOWN)
	check(race.weather==1 and root.get_node("Weather").mode=="rain","weather wheel")
	mouse(race,420,435,MOUSE_BUTTON_WHEEL_UP)
	mouse(race,420,495,MOUSE_BUTTON_LEFT)
	check(race.screen=="settings","settings click")
	var quality=race.prefs[0]
	mouse(race,400,181,MOUSE_BUTTON_LEFT)
	check(race.prefs[0]==(quality+1)%3,"quality click")
	mouse(race,400,605,MOUSE_BUTTON_LEFT)
	check(race.screen=="menu","settings back")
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
	mouse(race,125,273,MOUSE_BUTTON_LEFT)
	check(not paused and race.screen=="count","pause click")
	race.handle(KEY_ESCAPE)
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
	check(not race.wrong,"one tick")
	race.advance(0,0,.1)
	for i in 49: race.advance(4999-i,0,.02)
	check(not race.wrong,"wrong way before 1s")
	race.advance(4950,0,.02)
	check(race.wrong,"wrong way")
	race.advance(4951,0,.02)
	check(not race.wrong,"wrong way cleared")
	race.retry()
	race.switch("drive")
	race.path="user://test_event.sar"
	race.advance(510,20,1)
	check(race.missed and race.gate==1,"gate skipped")
	race.handle(KEY_R)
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
	mouse(race,222,575,MOUSE_BUTTON_LEFT)
	check(race.screen=="replay" and race.show!=null and not race.car.visible,"replay opens")
	if race.show:
		var seen={}
		for i in 900:
			race.show._process(1.0/30)
			seen[race.show.shot]=true
			var p=race.show.eye.global_position
			check(p.is_finite() and p.y>root.get_node("World").height_at(p.x,p.z)-.05,"replay camera under the ground")
			check(race.show.eye.global_position.distance_to(race.show.car.global_position)<100,"replay camera lost the car")
		check(seen.size()>=4,"replay cuts")
		check(race.show.car.global_position.distance_to(track.pose_at(race.show.clock*v).origin)<.6,"replay position")
		for i in 8:
			race.handle(KEY_C)
			race.show._process(1.0/30)
		race.handle(KEY_RIGHT)
		race.handle(KEY_LEFT)
		race.show.clock=race.show.length
		race.tick(1.0/60)
	check(race.screen=="result" and race.show==null and race.car.visible,"replay ends")
	mouse(race,222,525,MOUSE_BUTTON_LEFT)
	check(race.screen=="count","result click")
	for i in 20: race.handle(KEY_BACKSPACE)
	check(count==race.get_child_count() and race.screen=="count","retry")
	race.handle(KEY_ESCAPE)
	race.handle(KEY_UP)
	race.handle(KEY_ENTER)
	check(race.screen=="menu" and not paused,"menu return")
	race.auto=true
	race.start()
	race.retry()
	race.switch("drive")
	race.path="user://test_event.sar"
	for i in range(1,11): race.advance(fposmod(i*500,5000),0,10)
	check(race.screen=="result" and not race.record and not FileAccess.file_exists(race.path),"autoplay record")
	print("Race failures ",fails)
	quit(int(fails>0))
