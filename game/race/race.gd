extends Node3D

const Replay = preload("replay.gd")
const Dummy = preload("standin.gd")
const CAR = "res://vehicles/rally_car.tscn"
const OPTIONS = [["Low","Medium","High"],["70%","85%","100%"],["Mute","25%","50%","75%","100%"],["km/h","mph"],["Off","On"],["Off","On"],["Off","On"],["Off","On"]]
var prefs = [1,1,3,0,1,1,0,1]
var screen = "menu"
var back = "menu"
var row = 0
var vehicles
var index = 0
var weather = 0
var car
var ghost
var camera
var hud
var audio
var testing = false
var auto = false
var ready_ground = false
var warm_frames = 0
var capture = ""
var capture_delay = 0.0

var sweep = 0.0
var request_map := false
var download_error := ""
var download_bytes := 0
var download_size := 0
var mounting := false
var opening := false
var warm_menu := 0
var steady := 0
var steady_time := 0.
var hold_pose := 0.
var dip := 0.
var pending := Callable()
var preparing := 0
var stage_time := 0.
var stage_progress := 0.
var skip_dolly := false
var profile := false
var sample_start := 0
var sample_last := 0
var sample_worst := 0
var sample_frames := 0
const VIEWS = [0,2,4,3,1,0,0]
var result_angle := 0.
var countdown = 0.0
var elapsed = 0.0
class Route:
	var progress := 0.
	var good := 0.
	var gate := 1
	var missed := false
	var eligible := true ## the whole race
	var clean := true ## this lap
	var uncounted := false
	var cut := -1. # where the car left the road for a shortcut
	var left_start := false
	var previous := Vector3.ZERO
	var searched := Vector3.INF
	var anchor := Vector2.ZERO
	var stationary := 0.
	var reversing := 0.
	var wrong := false
	var river := false
	var rim := false
	var stuck := false

var route := Route.new()
var progress: float:
	get: return route.progress
	set(value): route.progress=value
var gate: int:
	get: return route.gate
var missed: bool:
	get: return route.missed
var wrong: bool:
	get: return route.wrong
var penalty = 0
var difficulty := Settings.START_DIFFICULTY
var rivals := Settings.START_RIVALS
var laps := Settings.START_LAPS
var lap := 1
var lap_start := 0.
var last_lap := 0.
var best_lap := 0.
var rank := 1
var standings := []
var grid_origin := Vector3.ZERO
var false_start := false
var field := preload("field.gd").new()
var simulation := false
var focused := true
var race_arg := ""
var records := ConfigFile.new()
var records_path := "user://race_times.cfg"
var menu_lap := 0.
var auto_idle := 0.
var auto_anchor := 0.
var damage := preload("damage.gd").new()
var slow_left := 0.
var preview
var times = {}
var record = false
var diff = 0.0
var flash = 0.0
var run = Replay.new()
var pb = Replay.new()
var path = ""
var show = null               ## the television replay while it runs
var menu_best = 0.0

func _ready():
	process_priority=10
	process_physics_priority=10
	_fit_barriers()
	process_mode=Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg=="--perf": profile=true
		if arg.begins_with("--race="): race_arg=arg.trim_prefix("--race=")
		if arg.begins_with("--eventpage="): capture=arg.trim_prefix("--eventpage=")
	auto=race_arg!="" or "--autoplay" in OS.get_cmdline_user_args() or capture=="drive"
	weather=Weather.MODES.find(Weather.mode)
	vehicles=load("res://vehicles/rally_car.gd").list() if ResourceLoader.exists(CAR) else Dummy.list()
	add_to_group("rally_control")
	if ResourceLoader.exists(CAR) and not simulation:
		preview=preload("showroom.gd").new()
		add_child(preview)
		preview.prepare(vehicles)
		if not testing: World.set_focus(preview)
		if capture in ["vehicle","weather"]:
			row=1 if capture=="vehicle" else 5
			capture="menu"
	var layer=CanvasLayer.new()
	add_child(layer)
	hud=preload("res://ui/stage.gd").new()
	hud.r=self
	layer.add_child(hud)
	audio=preload("res://audio/stage.gd").new()
	audio.r=self
	add_child(audio)
	var cfg=ConfigFile.new()
	prefs[0]=World.quality
	if not testing and cfg.load("user://rally.cfg")==OK:
		for i in prefs.size():
			prefs[i]=clampi(int(cfg.get_value("options",str(i),prefs[i])),0,OPTIONS[i].size()-1)
	if not testing:
		for i in vehicles.size():
			if str(vehicles[i].id)==str(cfg.get_value("last","car","jeep")): index=i
		if not "--weather" in " ".join(OS.get_cmdline_user_args()):
			weather=clampi(int(cfg.get_value("last","weather",weather)),0,2)
			if Weather.mode!=Weather.MODES[weather]: Weather.set_mode(Weather.MODES[weather])
		rivals=clampi(int(cfg.get_value("last","rivals",rivals)),0,5)
		laps=clampi(int(cfg.get_value("last","laps",laps)),1,5)
		difficulty=clampi(int(cfg.get_value("last","difficulty",difficulty)),0,2)
		if preview: preview.select(index)
		records.load(records_path)
	if auto:
		rivals=0
		laps=1
		if race_arg!="": parse_race(race_arg)
	apply()
	read_best()
	if capture=="maps": open_maps()
	if capture=="settings":
		switch("settings")
	opening=not testing and preview!=null and DisplayServer.get_name()!="headless"
	if not opening and request_map: choose_map("deosai")
	elif auto and not opening: start()
	elif not opening and not testing: _reveal()

# Event builds a deep box for each whole spectator pen, even with the
# back rows hidden. Match just the four visible rope spans on each bend.
func _fit_barriers():
	var event=get_node_or_null("../Event")
	if not event or event.get_script()!=preload("res://event/event.gd") or not event.body: return
	for shape in event.body.get_children():
		if not shape is CollisionShape3D or not shape.shape is BoxShape3D: continue
		if not shape.shape.size.is_equal_approx(Vector3(6.9,3,17.5)): continue
		for g in event.GROUPS:
			var centre=Track.pose_at(g[0],15*g[1]).origin
			if centre.distance_to(shape.position)>1.: continue
			for j in range(-8,8,4):
				var a=Track.pose_at(g[0]+j,11.6*g[1]).origin
				var b=Track.pose_at(g[0]+j+4,11.6*g[1]).origin
				var span=shape if j==-8 else CollisionShape3D.new()
				span.shape=BoxShape3D.new()
				span.shape.size=Vector3(.12,1.23,a.distance_to(b)+.06)
				span.transform=Transform3D(Basis.looking_at(b-a),a.lerp(b,.5)+Vector3.UP*.615)
				if span!=shape: event.body.add_child(span)
			break

func apply():
	if testing: return
	if World.quality!=prefs[0]: World.apply_quality(prefs[0])
	get_viewport().msaa_3d=Viewport.MSAA_2X if prefs[0]==2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale=[.70,.85,1.0][prefs[1]]
	AudioServer.set_bus_volume_db(0,linear_to_db(prefs[2]*.25))
	remember()

func parse_race(value: String):
	var parts=value.split(",")
	if parts.size()!=3: return
	rivals=clampi(int(parts[0]),0,5)
	laps=clampi(int(parts[2]),1,5)
	if parts[1].is_valid_int(): difficulty=clampi(int(parts[1]),0,2)
	else:
		for i in Settings.DIFFICULTY.size():
			if parts[1].to_lower()==Settings.DIFFICULTY[i].title.to_lower(): difficulty=i

func remember():
	if testing or auto or request_map: return
	var cfg=ConfigFile.new()
	cfg.set_value("last","map",World.map_id)
	cfg.set_value("last","car",str(vehicles[index].id))
	cfg.set_value("last","weather",weather)
	cfg.set_value("last","rivals",rivals)
	cfg.set_value("last","difficulty",difficulty)
	cfg.set_value("last","laps",laps)
	for i in prefs.size(): cfg.set_value("options",str(i),prefs[i])
	cfg.save("user://rally.cfg")

func save_path(id=World.map_id):
	return "user://%s%s_%s_%s_%d_%d.sar"%["" if id=="sarfaranga" else id+"_","race" if rivals else "trial",vehicles[index].id,Weather.MODES[weather],laps,difficulty]

func legacy_path():
	return "user://stage_%s_%s.sar"%[vehicles[index].id,Weather.MODES[weather]]

func read_best():
	var key=save_path()
	var saved: Vector2=records.get_value("records",key.get_file(),Vector2.ZERO)
	menu_best=saved.x
	menu_lap=saved.y
	if World.deosai or testing or rivals or laps>1 or menu_best: return
	var old=legacy_path()
	if not times.has(old):
		var last=Replay.new()
		last.restore(old,Track.checkpoints.size())
		times[old]=last.best
	menu_best=times[old]
	menu_lap=menu_best

func save_result():
	if auto: return
	var old: Vector2=records.get_value("records",path.get_file(),Vector2.ZERO)
	var prior=old.x if old.x>0 else pb.best
	record=route.eligible and (not prior or elapsed<prior)
	if record and not rivals and not run.invalid:
		run.best=elapsed
		run.save(path)
	if not route.eligible and not best_lap: return
	var fastest=best_lap if best_lap and (not old.y or best_lap<old.y) else old.y
	if laps==1 and prior: fastest=minf(fastest,prior)
	if testing and records_path=="user://race_times.cfg": return
	records.set_value("records",path.get_file(),Vector2(elapsed if record else prior,fastest))
	records.save(records_path)

func switch(page):
	# Direct navigation supersedes a scheduled cut. For pause, preserve
	# the destination so Resume cannot return to an abandoned finish.
	if page=="pause":
		_resolve()
		if screen not in ["pause","settings","controls"]: back=screen
	else:
		pending=Callable()
	if show and page not in ["pause","settings","replay"]: watch(false)
	if (screen=="loading")!=(page=="loading") and OS.has_feature("web") and not testing:
		JavaScriptBridge.eval("window.rallyStage && window.rallyStage(%s)"%("true" if page=="loading" else "false"))
	screen=page
	if not simulation: Engine.time_scale=Settings.CRASH_SLOW if page=="slow" else 1.
	if preview:
		preview.visible=live()
		if preview.visible and not preview.is_in_group("vehicle"): preview.add_to_group("vehicle")
		elif not preview.visible and preview.is_in_group("vehicle"): preview.remove_from_group("vehicle")
		if preview.visible:
			preview.eye.current=true
			if not testing: World.set_focus(preview)
	if car and page=="menu":
		read_best()
		field.suspend(true)
		car.controls_enabled=false
		car.hide()
		if car is RigidBody3D: car.freeze=true
		car.process_mode=Node.PROCESS_MODE_DISABLED
		if ghost: ghost.hide()
	row=0
	get_tree().paused=screen in ["pause","wreck"] or (screen in ["settings","controls"] and back!="menu")

func _exit_tree():
	Engine.time_scale=1.

# Change the scene only on a fully covered frame, even when paused.
func transition(action: Callable):
	if testing or Settings.SCREEN_DIP<=0.:
		action.call()
	else:
		pending=action

func _resolve():
	if not pending.is_valid(): return
	var action=pending
	pending=Callable()
	action.call()

func _fade(dt: float):
	if dip==0. and not pending.is_valid(): return
	var step=minf(dt/maxf(.001,Engine.time_scale),.04)*2./maxf(.001,Settings.SCREEN_DIP)
	if pending.is_valid():
		if dip<1.:
			dip=minf(1.,dip+step)
		else:
			_resolve()
	else:
		dip=maxf(0.,dip-step)

func start():
	if testing or auto: _stage()
	else:
		transition(_stage)

func _stage():
	remember()
	read_best()
	switch("loading")
	preparing=0
	stage_time=0.
	stage_progress=0.
	skip_dolly=false
	ready_ground=testing
	warm_frames=0
	sweep=Settings.DOLLY_TIME
	if testing:
		for i in 5: _prepare()
		if simulation:
			for i in rivals: field.add_driver(self)
		warm_frames=VIEWS.size()

# Keep expensive node builds in separate rendered frames. Never show a
# temporary camera, an incomplete grid or a half constructed rival.
func _prepare():
	var real=(not testing or simulation) and ResourceLoader.exists(CAR)
	var id=vehicles[index].id
	match preparing:
		0:
			field.clear()
			field=preload("field.gd").new()
			if car:
				car.free()
				if ghost: ghost.free()
				if camera: camera.free()
				car=null
				ghost=null
				camera=null
			path=save_path()
			if not testing and Weather.mode!=Weather.MODES[weather]: Weather.set_mode(Weather.MODES[weather])
			pb=Replay.new()
			if not testing and not rivals:
				if not pb.restore(path,Track.checkpoints.size()*laps) and laps==1 and not World.deosai:
					pb.restore(legacy_path(),Track.checkpoints.size())
		1:
			car=load(CAR).instantiate() if real else Dummy.new()
			car.process_mode=Node.PROCESS_MODE_PAUSABLE
			car.setup(id)
			if real:
				car.freeze=true
				car.racing=true
			add_child(car)
			car.autopilot=auto
			car.controls_enabled=false
			car.place(Track.pose_at(0.))
			damage=car.damage if real else preload("damage.gd").new()
			damage.impact.connect(_impact)
		2:
			field.prepare(self)
			var spot=field.grid(field.player_slot)
			car.place(Track.pose_at(spot.x,spot.y))
			if not testing:
				World.focus_ready.connect(func(): ready_ground=true,CONNECT_ONE_SHOT)
				World.set_focus(car)
			camera=load("res://vehicles/car_camera.gd").new() if real else Camera3D.new()
			add_child(camera)
			camera.current=true
			camera.process_mode=Node.PROCESS_MODE_PAUSABLE
			if real:
				camera.target=car
				camera.global_transform=camera.chase_pose(car.global_position,car.global_basis.z.slide(Vector3.UP).normalized())
		3:
			ghost=load("res://vehicles/ghost_car.tscn").instantiate() if real else Dummy.new()
			ghost.process_mode=Node.PROCESS_MODE_PAUSABLE
			ghost.setup(id)
			add_child(ghost)
			ghost.show_state(car.ghost_state())
		4:
			if field.plan and field.drivers.size()<rivals and not testing:
				field.add_driver(self)
				return
		_:
			if warm_frames<VIEWS.size():
				if "mode" in camera: camera.mode=VIEWS[warm_frames]
				warm_frames+=1
			return
	preparing+=1

# Half the work is loading the car and preparing the ground and grid.
# Completed rivals share a quarter. A solo run gives that share to shaders.
func _meter(dt: float):
	var target: float=[0.,.04,.16,.36,.44,.44][preparing]
	if ready_ground: target+=.06
	var traffic: float=.25 if rivals and field.plan else 0.
	if preparing>=4 and traffic>0.: target+=traffic*field.drivers.size()/rivals
	target+=(.5-traffic)*warm_frames/VIEWS.size()
	var change=maxf(0.,target-stage_progress)
	var step=minf(dt,.04)/maxf(.001,Settings.GRID_EASE)
	stage_progress=move_toward(stage_progress,minf(target,1.),step*maxf(change,.08))
	if ready_ground and warm_frames==VIEWS.size() and stage_progress>=.999: stage_progress=1.

func _begin_dolly():
	ghost.hide()
	if camera is CarCamera:
		var grid=field.traffic if field.plan else [car]
		camera.prepare_dolly(grid,1. if field.player_slot%2 or not field.plan else -1.)
	switch("sweep")
	if skip_dolly: _count()

func _count():
	retry()
	# Never count down in a window nobody is looking at.
	if not focused and not testing and not auto:
		back="count"
		switch("pause")

func retry():
	# A restart supersedes pending navigation. Only an unfinished grid must
	# run to completion before the car and ground can be used.
	if pending==_stage: _resolve()
	else: pending=Callable()
	if screen=="pause" and back=="loading": switch("loading")
	if screen=="loading" and not testing and (not ready_ground or warm_frames<VIEWS.size()):
		skip_dolly=true
		return
	if show: watch(false)
	if not car or not ghost: return
	if car.process_mode==Node.PROCESS_MODE_DISABLED:
		# A direct restart can land on the return half of the menu dip.
		car.process_mode=Node.PROCESS_MODE_PAUSABLE
		car.show()
		camera.current=true
		if not testing: World.set_focus(car)
	var first=screen=="sweep"
	var started=Time.get_ticks_usec() if profile else 0
	if camera is CarCamera:
		if first: camera.dolly(1.)
		else:
			camera.heading=Vector3.ZERO
			camera.impact=0.
	switch("count")
	read_best()
	run=Replay.new()
	penalty=0
	lap=1
	lap_start=0.
	last_lap=0.
	best_lap=0.
	rank=field.player_slot+1
	standings=[]
	false_start=false
	auto_idle=0.
	auto_anchor=field.grid(field.player_slot).x
	route=Route.new()
	damage.multiplier=Settings.DIFFICULTY[difficulty].player_damage
	damage.repair()
	slow_left=0.
	elapsed=0.0
	flash=0
	record=false
	diff=0
	ghost.hide()
	car.controls_enabled=false
	var spot=field.grid(field.player_slot)
	if car is RallyCar:
		car.freeze=false
		car.staging=true
		car.model.set_grime(0.)
		car.place(Track.pose_at(spot.x,spot.y),spot.x)
	else: car.place(Track.pose_at(spot.x,spot.y))
	var reset_at=Time.get_ticks_usec() if profile else 0
	field.reset(self)
	var reset_end=Time.get_ticks_usec() if profile else 0
	progress=spot.x
	route.good=progress
	grid_origin=car.global_position
	route.previous=grid_origin
	countdown=Settings.START_SECONDS
	audio.reset()
	audio.play("get_ready",true)
	audio.play("beep")
	if profile:
		sample_start=Time.get_ticks_usec()
		sample_last=started
		sample_frames=0
		sample_worst=0
		print("GRID %s player=%.2f ms rivals=%.2f ms audio=%.2f ms"%["first" if first else "retry",
			(reset_at-started)*.001,(reset_end-reset_at)*.001,(sample_start-reset_end)*.001])

func can_replay():
	return not run.invalid and run.frames.size()>run.STRIDE*30

func _director(jumped: bool):
	if pending.is_valid(): return
	if jumped:
		# The replay car has already teleported. Conceal this frame.
		dip=1.
		show.cut()
	else: transition(show.cut)

func watch(on: bool):
	if screen=="finish": _resolve()
	if on==(show!=null) or (on and (not can_replay() or not car or not ghost)): return
	pending=Callable()
	if on:
		show=preload("broadcast.gd").new()
		add_child(show)
		show.open(run,vehicles[index].id)
		if not testing: show.change_shot=_director
		show.process_mode=Node.PROCESS_MODE_PAUSABLE
		show.eye.current=true
		ghost.hide()
	else:
		show.free()
		show=null
		camera.current=true
	field.suspend(on)
	if car is RallyCar: car.freeze=on
	car.visible=not on
	car.process_mode=Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_PAUSABLE
	if not testing: World.set_focus(show.car if on else car)
	switch("replay" if on else "result")

func _impact(_kind: int, kmh: float, _point: Vector3):
	if camera and camera.has_method("shake"): camera.shake(kmh*Settings.CRASH_SHAKE)
	if damage.broken: route.eligible=false

func reset_car():
	if screen!="drive" or damage.broken: return
	var target=route.cut if route.cut>=0. else (progress if missed else minf(route.good,progress))
	_recover(minf(target,next_gate()-Settings.RECOVER_GAP),Settings.RECOVER_PENALTY)

func _recover(target: float,cost: int):
	target=field.free_station(target,car)
	if not is_finite(target): return
	field.protect()
	progress=target
	auto_anchor=race_distance()
	auto_idle=0.
	route.good=target
	if car is RallyCar: car.place(Track.pose_at(target),target)
	else: car.place(Track.pose_at(target))
	route.previous=car.global_position
	route.searched=Vector3.INF
	penalty+=cost
	elapsed+=cost
	route.missed=false
	route.uncounted=false
	route.cut=-1.
	route.river=false
	route.stuck=false
	route.rim=false
	route.stationary=0.
	route.reversing=0.
	route.wrong=false
	rank=field.position(self)
	flash=0.
	run.record(elapsed,race_distance(),car.ghost_state())
	audio.seek(progress)

func repair_car():
	if screen!="wreck" or difficulty!=0: return
	damage.repair(Settings.REPAIR_HEALTH)
	_recover(Track.checkpoints[gate-1],Settings.REPAIR_PENALTY)
	car.controls_enabled=true
	switch("drive")

func next_gate():
	return Track.length if gate==Track.checkpoints.size() else Track.checkpoints[gate]

func _drive(dt: float):
	if damage.broken:
		route.eligible=false
		route.clean=false
		car.controls_enabled=false
		slow_left=Settings.CRASH_DURATION
		switch("slow")
		return
	var pos: Vector3=car.global_position
	var flat=Vector2(pos.x,pos.z)
	route.rim=not World.FINE.grow(-Settings.RIM_WARNING).has_point(flat)
	if not World.FINE.grow(-Settings.RIM_RETURN).has_point(flat):
		_recover(minf(route.good,progress),0)
		return
	route.river="wading" in car and car.wading
	var trying="throttle" in car and maxf(car.throttle,car.brake_amount)>Settings.RECOVER_PEDAL
	if not trying or route.stationary==0. or flat.distance_to(route.anchor)>Settings.RECOVER_MOVE:
		route.anchor=flat
		route.stationary=0.
	if trying: route.stationary+=dt
	route.stuck=car.global_basis.y.y<Settings.RECOVER_UP or route.stationary>=Settings.RECOVER_WAIT-.000001
	var p=Track.locate(pos,fposmod(progress,Track.length))
	if p.distance>Settings.ROAD_SEARCH and pos.distance_to(route.searched)>=Settings.ROAD_RECHECK:
		# Sample every 20 m, then refine with the normal 60 m search.
		var best=INF
		var near_s=0.
		var points: PackedVector3Array=Track.points
		for i in range(0,points.size(),Settings.ROAD_STRIDE):
			var gap: Vector3=points[i]-pos
			var d: float=gap.x*gap.x+gap.z*gap.z
			if d<best:
				best=d
				near_s=i*Track.step
		p=Track.locate(pos,near_s)
		route.searched=pos
	if "s" in car: car.s=p.s
	advance(p.s,p.distance,dt)

# Fraction along the swept path and distance across the gate. A jump in
# nearest road station alone can never award a checkpoint.
func crossing(a: Vector3,b: Vector3,line: float) -> Vector2:
	var centre=Track.pos_at(line)
	var forward=Track.dir_at(line).slide(Vector3.UP).normalized()
	var start=(a-centre).dot(forward)
	var end=(b-centre).dot(forward)
	if start>=0. or end<0.: return Vector2(-1,INF)
	var f=-start/(end-start)
	return Vector2(f,(a.lerp(b,f)-centre).slide(Vector3.UP).length())

func advance(s: float,distance: float,dt: float):
	var old=progress
	var delta=wrapf(s-progress,-Track.length*.5,Track.length*.5)
	progress+=delta
	if s>Track.checkpoints[1]*.5 and s<(Track.checkpoints[-1]+Track.length)*.5:
		route.left_start=true
	route.reversing=route.reversing+dt if delta<-.25*dt else 0.
	route.wrong=route.reversing>=1.-.000001
	var line=next_gate()
	if route.cut<0. and delta>Settings.ROAD_CUT and car.global_position.distance_to(route.previous)<Settings.ROAD_SEARCH:
		# The nearest road is now another leg of a loop. Gates count again from where the car left.
		route.cut=old
		route.missed=true
		route.eligible=false
		route.clean=false
	elif route.cut>=0. and progress<=route.cut+Settings.ROAD_SEARCH:
		route.cut=-1.
		route.missed=false
	var pos: Vector3=car.global_position
	var before=route.previous
	route.previous=pos
	var pass_at=crossing(before,pos,line)
	var finish=gate==Track.checkpoints.size()
	if route.cut<0. and pass_at.y<=Settings.CHECKPOINT_WIDTH+.0005:
		# Re-anchor after a loop cut or a return through a missed checkpoint.
		progress=line+wrapf(s-line,-Track.length*.5,Track.length*.5)
		route.missed=false
		route.uncounted=false
		var t=elapsed+dt*pass_at.x
		run.splits.append(t)
		if pb.best: diff=t-pb.splits[run.splits.size()-1]
		flash=2.0
		if finish:
			last_lap=t-lap_start
			if route.clean and (best_lap==0. or last_lap<best_lap): best_lap=last_lap
			if lap==laps:
				elapsed=t
				run.record(t,race_distance(),car.ghost_state())
				_finish()
				return
			lap+=1
			lap_start=t
			route.clean=true
			progress-=Track.length
			route.gate=1
			route.good=0.
			route.left_start=false
			audio.seek(0.)
			audio.play("checkpoint",true)
		else:
			route.gate+=1
			route.good=line
			var calls=["checkpoint","good_pace","keep_pushing","checkpoint","good_pace","on_track","well_done","keep_pushing"]
			audio.play("last_sector" if gate==Track.checkpoints.size() else calls[(gate-2)%calls.size()],true)
	else:
		# Ignore distant extensions of this line on unrelated bends. A cut
		# that jumps over the expected station still requires a return.
		var near_line=absf(wrapf(s-line,-Track.length*.5,Track.length*.5))<Settings.ROAD_SEARCH
		var bypass=old<line and progress>=line and (not near_line or delta>Settings.ROAD_SEARCH)
		if (near_line and pass_at.x>=0.) or bypass:
			route.missed=true
			route.eligible=false
			route.clean=false
		var at_start=absf(wrapf(s,-Track.length*.5,Track.length*.5))<Settings.ROAD_SEARCH
		if at_start and (missed or gate>1 or route.left_start) and crossing(before,pos,0.).x>=0.:
			route.missed=true
			route.eligible=false
			route.clean=false
			route.uncounted=true
	if not missed and not route.river and not route.stuck and distance<=Track.half_width and progress<next_gate():
		route.good=progress
	elapsed+=dt
	flash-=dt
	if pb.best and flash<=0: diff=elapsed-pb.time_at(race_distance())
	if not run.invalid and run.frames.size()/run.STRIDE<=floori(elapsed*15+.000001):
		run.record(elapsed,race_distance(),car.ghost_state())
	ghost.visible=pb.best>0 and prefs[5] and elapsed<=pb.best
	if ghost.visible:
		if "model" in ghost and "show" in ghost.model: ghost.model.show=smoothstep(3.2,6.5,ghost.global_position.distance_to(car.global_position))
		ghost.show_state(pb.sample(elapsed))

func race_distance() -> float:
	return (lap-1)*Track.length+progress

func _finish():
	save_result()
	result_angle=0.
	ghost.hide()
	car.controls_enabled=false
	standings=field.results(self)
	var totals=[]
	for i in standings.size():
		var entry=standings[i]
		if entry.player: rank=i+1
		else: totals.append("%.2f"%entry.total if is_finite(entry.total) else "DNF")
	if race_arg!="": _report(totals,"%.2f"%elapsed,laps)
	if not simulation:
		for d in field.drivers: d.car.controls_enabled=false
	screen="finish"
	transition(switch.bind("result"))
	audio.play("new_record" if record else "stage_complete",true)

func _report(totals: Array,total: String,completed: int):
	print("RACE position=%d of=%d laps=%d total=%s best_lap=%.2f rivals=[%s]"%[rank,rivals+1,completed,total,best_lap,",".join(totals)])

func _physics_process(dt):
	if not testing or simulation: tick(dt)

func tick(dt):
	if screen=="loading" and ready_ground and warm_frames>=VIEWS.size() and (testing or stage_progress>=1.) and not pending.is_valid():
		transition(_begin_dolly)
	elif screen=="sweep" and not pending.is_valid():
		sweep-=dt
		if sweep<=.000001: _count()
	elif screen=="count":
		if not false_start and car.global_position.slide(Vector3.UP).distance_to(grid_origin.slide(Vector3.UP))>Settings.START_TOLERANCE:
			false_start=true
			penalty+=Settings.START_PENALTY
		var n=ceil(countdown)
		countdown-=dt
		if countdown<.00001:
			switch("drive")
			if car is RallyCar: car.staging=false
			if false_start:
				var spot=field.grid(field.player_slot)
				if car is RallyCar: car.place(Track.pose_at(spot.x,spot.y),spot.x)
				else: car.place(Track.pose_at(spot.x,spot.y))
				route.previous=car.global_position
			field.release()
			car.controls_enabled=true
			elapsed=float(penalty)
			audio.play("go")
			run.record(elapsed,progress,car.ghost_state())
		elif ceil(countdown)<n:
			audio.play("beep")
	elif screen=="drive":
		field.step(self,dt)
		_drive(dt)
		if screen=="drive":
			rank=field.position(self)
			if auto and (race_arg!="" or simulation): _auto_recover(dt)
	elif screen=="result" and simulation:
		field.step(self,dt)
	elif screen=="slow":
		field.step(self,dt)
		slow_left-=dt/Settings.CRASH_SLOW
		if slow_left<=.000001:
			if simulation: switch("result")
			else:
				if race_arg!="":
					var totals=[]
					for entry in field.results(self):
						if not entry.player: totals.append("%.2f"%entry.total if is_finite(entry.total) else "DNF")
					rank=rivals+1
					_report(totals,"DNF",lap-1)
				if camera is CarCamera: camera.outside()
				switch("wreck")
	elif screen=="replay":
		progress=show.s
		if show.finished() and not pending.is_valid(): transition(watch.bind(false))

# Keep an unattended benchmark running after a spin. Charge normal recovery time.
func _auto_recover(dt: float):
	auto_idle+=dt
	if race_distance()-auto_anchor>=Settings.RECOVER_MOVE and not missed and not route.river:
		auto_anchor=race_distance()
		auto_idle=0.
	if auto_idle>=Settings.RECOVER_WAIT:
		reset_car()

func live():
	return preview!=null and (screen=="menu" or (screen in ["settings","controls","maps","download"] and back=="menu"))

func _reveal():
	hold_pose=Settings.COVER_FADE
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.rallyReady && window.rallyReady(%f)"%Settings.COVER_FADE)

func _opening_frame(dt: float):
	# Draw every body once under the cover, so changing the car never stalls.
	# Weather only changes numbers in the same shaders and needs no pass of its own.
	# A slow PC never reaches steady frames: a short fixed wait must be enough.
	var n=preview.models.size()
	if warm_menu<n: preview.opening(warm_menu)
	elif warm_menu==n: preview.opening(index)
	elif World.focus_pending and warm_menu<n+120: pass
	else:
		steady+=1
		steady_time+=dt
		if (steady>=5 and dt<.1) or steady_time>Settings.MENU_SETTLED:
			opening=false
			_reveal()
			if request_map: choose_map("deosai")
			elif auto: start()
	warm_menu+=1

func _result_view(dt: float):
	result_angle=fmod(result_angle+dt*Settings.RESULT_ORBIT,TAU)
	var side: Vector3=car.global_basis.x
	camera.orbit(atan2(side.x,side.z)+sin(result_angle)*Settings.RESULT_ARC)
	# Orbit owns this frame, including when the finish was seen from the cockpit.
	car.model.driver.show()
	car.model.cabin.mesh=car.model.exterior
	camera.fov=Settings.RESULT_FOV
	var viewport_size=get_viewport().get_visible_rect().size
	var aspect=viewport_size.x/maxf(viewport_size.y,1.)
	var width=minf(aspect,16./9.)
	var offset=Settings.RESULT_FRAME if rivals or laps>1 else Settings.RESULT_FRAME*.65
	var centre: Vector3=car.get_global_transform_interpolated().origin+Vector3.UP*.25
	var arm: Vector3=camera.global_position-(car.global_position+Vector3.UP*.25)
	var eye=centre+arm.normalized()*Settings.RESULT_DISTANCE*(16./9.)/width
	eye.y=maxf(eye.y,World.height_at(eye.x,eye.z)+.5)
	camera.look_at_from_position(eye,centre)
	camera.rotate_object_local(Vector3.UP,atan(offset*2.*tan(deg_to_rad(camera.fov*.5))*width))

func open_maps():
	back="menu"
	switch("maps")
	row=World.MAPS.find(World.map_id)


func choose_map(id: String):
	request_map=false
	if id==World.map_id:
		switch("menu")
		return
	download_error=""
	download_bytes=0
	download_size=0
	switch("download")
	if World.installed(id):
		mounting=true
		get_parent().change_map.call_deferred(id)
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("window.rallyMap.start()")
	else:
		download_error="The Deosai data is missing. Install the map and retry."


func cancel_download():
	if OS.has_feature("web"): JavaScriptBridge.eval("window.rallyMap.cancel()")
	open_maps()
	remember()


func _download():
	if mounting or download_error or not OS.has_feature("web"): return
	var job=JavaScriptBridge.get_interface("window").rallyMap
	download_bytes=int(job.loaded)
	download_size=int(job.total)
	if job.error:
		download_error=str(job.error)
		return
	if not job.done: return
	# /tmp is the browser's in-memory file system. The HTTP cache holds
	# the content-addressed chunks. Never put a second pack in player saves.
	var file=FileAccess.open("/tmp/deosai.pck",FileAccess.WRITE)
	var ok=file!=null and file.store_buffer(JavaScriptBridge.js_buffer_to_packed_byte_array(job.data))
	if file: file.close()
	job.data=null
	if not ok or not ProjectSettings.load_resource_pack("/tmp/deosai.pck",false) or not World.installed("deosai"):
		download_error="Could not open the Deosai download. Retry or return to Sarfaranga."
		return
	mounting=true
	get_parent().change_map.call_deferred("deosai")


func _process(_dt):
	if screen=="download": _download()
	if opening:
		_opening_frame(_dt)
		return
	_fade(_dt)
	if sample_start>0:
		var now=Time.get_ticks_usec()
		sample_worst=maxi(sample_worst,now-sample_last)
		sample_last=now
		sample_frames+=1
		if now-sample_start>=3000000:
			print("GRID next 3s fps=%.1f worst=%.2f ms"%[(sample_frames-1)*1e6/(now-sample_start),sample_worst*.001])
			sample_start=0
	if live():
		hold_pose=maxf(0.,hold_pose-_dt)
		preview.frame(_dt if hold_pose<=0. else 0.)
	if capture!="" and screen==capture:
		capture_delay+=_dt
		if capture_delay>1.6:
			capture=""
			await RenderingServer.frame_post_draw
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--out="):
					get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--out="))
					print("SHOT ",screen)
					audio.shutdown()
					await get_tree().create_timer(.3).timeout
					get_tree().quit()
	if testing: return
	if screen=="loading":
		stage_time+=_dt
		if dip<=0. and stage_time>.04:
			_prepare()
			_meter(_dt)
		return
	if not camera or not car: return
	if screen=="sweep" and camera is CarCamera:
		camera.dolly(1.-sweep/maxf(.001,Settings.DOLLY_TIME))
	elif screen=="result" and camera.has_method("orbit"):
		_result_view(_dt)
	elif not camera.has_method("orbit"):
		camera.transform=car.transform.translated_local(Vector3(0,3,7))
		camera.look_at(car.position)
	if "shake_enabled" in camera: camera.shake_enabled=bool(prefs[4])
	

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN]: focused=true
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: focused=false
	# A hidden or unfocused window stops the clock and the engine.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and (screen=="slow" or (not testing and not auto and screen in ["count","drive"])):
		back=screen
		switch("pause")

func _input(e):
	if not hud or opening or pending.is_valid(): return
	var tap=e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION)
	if tap and e.pressed and screen in ["loading","sweep","replay","pause"]:
		var point=hud.get_global_transform_with_canvas().affine_inverse()*e.position
		if screen=="sweep" or (screen=="loading" and Rect2(64,600,248,76).has_point(point)):
			handle(KEY_ENTER)
			return
		if screen=="pause" and Rect2(64,518,208,48).has_point(point):
			handle(KEY_K)
			return
		if screen=="replay":
			for i in hud.REPLAY_KEYS.size():
				if hud.replay_rect(i).has_point(point): handle(hud.REPLAY_KEYS[i])
			return
	if screen=="drive" and tap and e.pressed and hud.show_recover():
		var p=hud.get_global_transform_with_canvas().affine_inverse()*e.position
		if hud.recover_rect().has_point(p):
			reset_car()
			get_viewport().set_input_as_handled()
			return
	# The first touch only brings up the button.
	if e is InputEventScreenTouch: hud.touch=true
	if (e is InputEventMouseMotion or e is InputEventMouseButton or e is InputEventScreenTouch) and screen in hud.LAYOUT:
		if e is InputEventMouseButton and e.device==InputEvent.DEVICE_ID_EMULATION: return
		var pos=hud.get_global_transform_with_canvas().affine_inverse()*e.position
		var slot=hud.hit(screen,pos)
		if e is InputEventMouseMotion:
			hud.hover=slot
			if slot>=0: row=slot
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			var button=MOUSE_BUTTON_LEFT if e is InputEventScreenTouch else e.button_index
			var edit=(screen=="menu" and slot in range(1,6)) or (screen=="settings" and slot in range(8))
			if button in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				if edit:
					row=slot
					handle(KEY_LEFT if button==MOUSE_BUTTON_WHEEL_UP else KEY_RIGHT)
				elif slot>=0: handle(KEY_UP if button==MOUSE_BUTTON_WHEEL_UP else KEY_DOWN)
			elif slot>=0 and button==MOUSE_BUTTON_LEFT:
				row=slot
				if screen=="menu" and slot==5:
					var choice=hud.weather_at(pos)
					if choice!=weather: handle(KEY_RIGHT if choice==(weather+1)%3 else KEY_LEFT)
				else: handle(KEY_LEFT if edit and hud.previous(pos) else KEY_ENTER)
	elif e is InputEventJoypadButton and e.pressed:
		var buttons={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_DOWN:KEY_DOWN,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_START:KEY_ESCAPE,JOY_BUTTON_BACK:KEY_BACKSPACE,JOY_BUTTON_X:KEY_R,JOY_BUTTON_Y:KEY_C}
		if e.button_index==JOY_BUTTON_Y and screen in ["menu","pause","controls"]: handle(KEY_K)
		elif e.button_index in buttons: handle(buttons[e.button_index])
	elif e is InputEventKey and e.pressed and not e.echo:
		handle(e.keycode)

func handle(k):
	if pending.is_valid() or screen=="finish" or mounting: return
	if screen=="download":
		if k==KEY_ESCAPE: cancel_download()
		elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and download_error: row=1-row
		elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if download_error and row==0: choose_map("deosai")
			else: cancel_download()
		return
	if screen=="maps":
		if k==KEY_ESCAPE:
			switch("menu")
		elif k in [KEY_LEFT,KEY_RIGHT]:
			row=1 if k==KEY_RIGHT else 0
		elif k in [KEY_UP,KEY_DOWN]:
			row=posmod(row+(1 if k==KEY_DOWN else -1),3)
		elif k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
			if row<2: choose_map(World.MAPS[row])
			else: switch("menu")
		return
	if screen=="menu" and k==KEY_M:
		open_maps()
		return
	if k==KEY_K and screen in ["menu","pause","count","drive"]:
		hud.help_from=screen
		if screen!="pause": back=screen
		switch("controls")
		return
	if screen=="controls":
		if k in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_K,KEY_SPACE]: switch(hud.help_from)
		return
	if screen=="sweep" and k in [KEY_ENTER,KEY_KP_ENTER]:
		transition(_count)
		return
	if screen in ["count","drive","sweep","slow"]:
		if k==KEY_ESCAPE and screen!="sweep":
			back=screen
			switch("pause")
		elif k==KEY_BACKSPACE: transition(_count)
		elif k==KEY_R and screen=="drive": reset_car()
		return
	if screen=="loading":
		if k in [KEY_ENTER,KEY_KP_ENTER]: skip_dolly=true
		return
	if screen in ["wreck","pause","result"] and k==KEY_BACKSPACE:
		transition(_count)
		return
	if screen=="pause" and k==KEY_R and back=="drive":
		switch("drive")
		reset_car()
		return
	if screen=="replay":
		if k in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_BACKSPACE]: transition(watch.bind(false))
		elif k==KEY_C: transition(show.next_camera)
		elif k in [KEY_LEFT,KEY_RIGHT]: transition(show.skip.bind(10 if k==KEY_RIGHT else -10))
		return
	if k==KEY_ESCAPE:
		if screen=="menu": row=0
		elif screen=="pause": switch(back)
		elif screen=="settings": switch("pause" if back!="menu" else "menu")
		else: transition(switch.bind("menu"))
		return
	var n=hud.rows(screen)
	if k==KEY_DOWN or k==KEY_UP: row=posmod(row+(1 if k==KEY_DOWN else -1),n)
	var d=-1 if k==KEY_LEFT else 1
	# The handbrake key may still be down at the finish, so it does not confirm there.
	var ok=k in [KEY_ENTER,KEY_KP_ENTER] or (k==KEY_SPACE and screen not in ["result","wreck"])
	if not ok and k not in [KEY_LEFT,KEY_RIGHT]: return
	hud.press(row)
	match screen:
		"menu":
			if row==1:
				index=posmod(index+d,vehicles.size())
				if preview: preview.select(index)
				read_best()
				remember()
			elif row in [2,3,4]:
				if row==2: rivals=posmod(rivals+d,6)
				if row==3: difficulty=posmod(difficulty+d,3)
				if row==4: laps=1+posmod(laps-1+d,5)
				read_best()
				remember()
			elif row==5:
				weather=posmod(weather+d,3)
				Weather.set_mode(Weather.MODES[weather])
				if preview and Weather.wetness==0:
					for m in preview.models: m.paint.set_shader_parameter("sweep",0.0)
				read_best()
				remember()
			elif ok and row==0:
				audio.play("beep")
				start()
			elif ok and row==8: open_maps()
			elif ok and row==7: handle(KEY_K)
			elif ok:
				back="menu"
				switch("settings")
		"settings":
			if row<8:
				prefs[row]=posmod(prefs[row]+d,OPTIONS[row].size())
				apply()
			elif ok: handle(KEY_ESCAPE)
		"pause":
			if ok:
				match row:
					0: switch(back)
					1: transition(_count)
					2: switch("settings")
					3: transition(switch.bind("menu"))
		"wreck":
			if ok:
				if row==0 and difficulty==0: repair_car()
				elif row==n-2: transition(_count)
				else: transition(switch.bind("menu"))
		"result":
			if ok:
				if row==0:
					if record and not rivals and run.best: pb=run
					transition(_count)
				elif row==1 and can_replay(): transition(watch.bind(true))
				else: transition(switch.bind("menu"))
